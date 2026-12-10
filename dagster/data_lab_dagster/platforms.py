"""The data platforms benchmark: one TPC-H pipeline, raw -> hot storage -> curated, on every platform.

Its own job, data_platforms_job, separate from the sources' pipelines (pipeline.py). Each platform is a
partition of the same assets, and the dbt target the dbt step runs:

    duckdb      dbt target dev: DuckDB in memory, nothing persists
    ducklake    dbt target lake: DuckDB + the one DuckLake, schema plat
    clickhouse  dbt target clickhouse: a server started for the run (data-platforms/clickhouse/start.sh)
    snowflake   dbt target snowflake: Snowflake on AWS us-east-1, which cannot use the Hugging Face S3
                endpoint: the raw files are copied into its internal stage before dbt, the marts out of it
                after (snowflake_stage.py), both timed in the record as stage.in and stage.out
    ducklake_iceberg  dbt target lake, into its own schema plat_iceberg, and then every table of it
                published as Iceberg, metadata only (iceberg.py): the step's time, apart from dbt's, is
                in the record as iceberg.seconds
    ducklake_local  dbt target lake_local: DuckLake with its catalog in a DuckDB file in the run's own
                container, data in S3 as usual: what the Neon catalog's distance costs (an experiment,
                not a platform anyone would run: the catalog goes with the container)
    duckdb_lake  dbt target duckdb_lake: plain DuckDB as a lake for one writer and many readers. Every model
                is parquet in S3 (the fact tables split by year) and a view over it in a DuckDB file that
                holds nothing else (dbt/macros/plat_lake.sql); after dbt, the file is uploaded as the lake's
                catalog, catalog/latest.duckdb, and readers attach it from S3, read only. The upload is
                part of its time, in the record as catalog.seconds

The raw files are the same for every platform: generated once per scale into data-platforms/_tpch/sf<scale>/
and copied (server-side) into each platform's folder. After a successful build the step also measures what
the platform keeps (measure.footprint), four TPC-H queries on it (measure.reads), and a re-run in which one
mart changed: rebuilt from the kept tables where there are any, from raw where there are none. None of these
count in the raw-to-curated time.

Three steps per platform, each in that platform's own folders of the two buckets:

1. raw (plat_raw/<table>): DuckDB's tpch extension generates the tables at the run's scale factor and
   writes them as parquet to s3://data-lab-raw/data-platforms/<platform>/tpch/sf<scale>/<table>.parquet.
   Skipped when the files are there: the data is the same every time, so it isn't part of the timing.
2. hot (plat/<model>): `dbt build --target <target>`: every model a table in the platform's hot storage,
   every test run on it, then (on-run-end, macros/plat.sql) the marts copied to
   s3://data-lab-curated/data-platforms/<platform>/tpch/sf<scale>/mart/<mart>.parquet. This is the timed
   step: raw to curated. It writes a record of the run, with the machine's resources and the time each
   model and test took, to .../sf<scale>/runs/<time>_<run id>.json in the curated bucket. The time that
   counts is dbt's own (dbt.elapsed_seconds in the record): the Dagster step around it adds its event
   logging, which is kept apart as dagster_step_seconds.
3. curated (plat_curated/<mart>): checks that each mart's file was written by this run, and records its
   rows and size.

    dagster job execute -m data_lab_dagster.definitions -j data_platforms_job \\
        --tags '{"dagster/partition": "duckdb", "scale": "1"}'

The scale factor is the run's `scale` tag (default 1: about 6 million order lines). See
data-platforms/README.md for each platform's setup and the GitHub Actions workflow that runs it.
"""

import datetime as dt
import json
import os
import resource
import time

import boto3
import dagster as dg
import duckdb
from boto3.s3.transfer import TransferConfig
from botocore.config import Config
from botocore.exceptions import ClientError
from dagster_dbt import DbtCliResource, dbt_assets, get_asset_key_for_model

from data_lab_dagster import machine
from data_lab_dagster.pipeline import dbt_project

GROUP = "data_platforms"
FOLDER = "data-platforms"  # dbt/models/<FOLDER>/ and the buckets' <FOLDER>/
TARGETS = {
    "duckdb": "dev",
    "ducklake": "lake",
    "clickhouse": "clickhouse",
    "snowflake": "snowflake",
    "ducklake_iceberg": "lake",
    "ducklake_local": "lake_local",
    "duckdb_lake": "duckdb_lake",
}
# Platforms whose tables outlive the run: a changed mart rebuilds from their kept tables. The others start
# from the raw files again (DuckDB in memory; ClickHouse's server is gone with its run's container).
PERSISTENT = {"ducklake", "ducklake_iceberg", "ducklake_local", "snowflake", "duckdb_lake"}
RERUN_MART = "plat_mart_customer_value"  # the mart the re-run test changes
TABLES = ["region", "nation", "supplier", "customer", "orders", "lineitem"]
PARTITIONS = dg.StaticPartitionsDefinition(list(TARGETS))


def raw_bucket() -> str:
    return os.environ.get("DATALAB_S3_RAW_BUCKET", "data-lab-raw")


def curated_bucket() -> str:
    return os.environ.get("DATALAB_S3_CURATED_BUCKET", "data-lab-curated")


def scale_of(context: dg.AssetExecutionContext) -> str:
    """The run's TPC-H scale factor, as the folder spells it: "1", "10", "0.1"."""
    tag = context.run.tags.get("scale", "1")
    try:
        scale = float(tag)
    except ValueError:
        raise dg.Failure(f"scale tag must be a number, got {tag!r}") from None
    if not 0 < scale <= 1000:
        raise dg.Failure(f"scale must be in (0, 1000], got {scale}")
    return f"{scale:g}"


def prefix(platform: str, scale: str) -> str:
    """The platform's folder for a scale, in either bucket (macros/plat.sql's plat_prefix())."""
    return f"{FOLDER}/{platform}/tpch/sf{scale}"


def s3_client(**config):
    """boto3 for the buckets; `config` adds to its botocore Config (generate() waits longer on large uploads)."""
    return boto3.client(
        "s3",
        endpoint_url=os.environ["DATALAB_S3_ENDPOINT"],
        region_name=os.environ.get("DATALAB_S3_REGION", "us-east-1"),
        aws_access_key_id=os.environ["DATALAB_S3_ACCESS_KEY"],
        aws_secret_access_key=os.environ["DATALAB_S3_SECRET_ACCESS_KEY"],
        # The HF S3 API wants path-style URLs and rejects newer boto3 checksum defaults.
        config=Config(
            s3={"addressing_style": "path"},
            request_checksum_calculation="when_required",
            response_checksum_validation="when_required",
            **config,
        ),
    )


def head(s3, bucket: str, key: str) -> dict | None:
    try:
        return s3.head_object(Bucket=bucket, Key=key)
    except ClientError as e:
        if e.response["Error"]["Code"] in ("404", "NoSuchKey", "NotFound"):
            return None
        raise


# Wait out the buckets' throttling (HTTP 503 SlowDown) rather than fail: as dbt's profiles.yml sets it.
DUCKDB_HTTP = {"http_retries": 8, "http_retry_throttled_wait_ms": 1000, "http_retry_quota_throttled": False}


def duckdb_s3() -> duckdb.DuckDBPyConnection:
    """An in-memory DuckDB that reads and writes both buckets."""
    con = duckdb.connect()
    # installed here too: ClickHouse's and Snowflake's runs have no dbt-duckdb to install it first
    con.execute("install httpfs; load httpfs")
    for name, value in DUCKDB_HTTP.items():
        con.execute(f"set {name} = {str(value).lower()}")
    endpoint = os.environ["DATALAB_S3_ENDPOINT"].removeprefix("https://").removeprefix("http://")
    con.execute(
        "create secret (type s3, key_id ?, secret ?, region ?, endpoint ?, url_style 'path')",
        [
            os.environ["DATALAB_S3_ACCESS_KEY"],
            os.environ["DATALAB_S3_SECRET_ACCESS_KEY"],
            os.environ.get("DATALAB_S3_REGION", "us-east-1"),
            endpoint,
        ],
    )
    return con


def local_catalog() -> str:
    """ducklake_local's catalog file: PLATFORMS_LOCAL_CATALOG (run.sh sets it, and dbt's lake_local reads it)."""
    import tempfile

    default = os.path.join(tempfile.gettempdir(), "plat_ducklake_local.ducklake")
    return os.environ.get("PLATFORMS_LOCAL_CATALOG") or default


def duckdb_lake_path() -> str:
    """duckdb_lake's DuckDB file while it is built: PLATFORMS_DUCKDB_LAKE_PATH (run.sh sets it, dbt's
    duckdb_lake target reads it)."""
    import tempfile

    default = os.path.join(tempfile.gettempdir(), "plat_duckdb_lake.duckdb")
    return os.environ.get("PLATFORMS_DUCKDB_LAKE_PATH") or default


def duckdb_lake_catalog(scale: str) -> str:
    """The key, in the curated bucket, of duckdb_lake's catalog as readers attach it."""
    return f"{prefix('duckdb_lake', scale)}/catalog/latest.duckdb"


def publish_catalog(scale: str, log=print) -> dict:
    """duckdb_lake's commit: its DuckDB file, views only, uploaded over the catalog readers attach. One PUT,
    so a reader attaches the old file or the new one, never half of each."""
    path, key = duckdb_lake_path(), duckdb_lake_catalog(scale)
    t0 = time.perf_counter()
    s3_client().upload_file(path, curated_bucket(), key)
    seconds = round(time.perf_counter() - t0, 2)
    log(f"catalog s3://{curated_bucket()}/{key}: {os.path.getsize(path)} bytes in {seconds} s")
    return {"seconds": seconds, "bytes": os.path.getsize(path), "path": f"s3://{curated_bucket()}/{key}"}


def shared(scale: str) -> str:
    """The raw files every platform copies, generated once per scale."""
    return f"{FOLDER}/_tpch/sf{scale}"


def generate(scale: str, log=print) -> None:
    """TPC-H at the scale into the shared folder, the tables not there yet. Into a DuckDB file rather than
    memory, in steps from sf30 up (dbgen's children/step), so large scales fit a machine's disk, not its RAM.
    Each table is written to a local file and uploaded with boto3, which retries: DuckDB's own S3 writer
    does not retry a multipart upload's completion, and at sf100 the order lines are ~13 GB."""
    # The buckets take minutes to complete a multi-GB multipart upload: boto3's 60 s read timeout gave up on
    # sf100's orders. Wait up to 30 minutes a request, retry more, and send larger parts (fewer to assemble).
    s3 = s3_client(read_timeout=1800, retries={"max_attempts": 10, "mode": "standard"})
    transfer = TransferConfig(multipart_chunksize=256 * 1024 * 1024, max_concurrency=8)
    todo = [t for t in TABLES if not head(s3, raw_bucket(), f"{shared(scale)}/{t}.parquet")]
    if not todo:
        return
    import tempfile

    with tempfile.TemporaryDirectory(dir=os.environ.get("PLATFORMS_TMP")) as tmp:
        con = duckdb.connect(f"{tmp}/tpch.duckdb")
        con.execute(f"set temp_directory = '{tmp}/spill'")
        con.execute("install tpch; load tpch")
        sf = float(scale)
        steps = max(1, int(sf // 10)) if sf >= 30 else 1
        for step in range(steps):
            chunk = f", children = {steps}, step = {step}" if steps > 1 else ""
            con.execute(f"call dbgen(sf = {sf}{chunk})")
            log(f"generated TPC-H sf{scale}, step {step + 1} of {steps}")
        for table in todo:
            local = f"{tmp}/{table}.parquet"
            con.execute(f"copy {table} to '{local}' (format parquet, compression zstd, row_group_size 1000000)")
            s3.upload_file(local, raw_bucket(), f"{shared(scale)}/{table}.parquet", Config=transfer)
            os.remove(local)
            log(f"wrote s3://{raw_bucket()}/{shared(scale)}/{table}.parquet")
        con.close()


def delete_prefix(bucket: str, key_prefix: str) -> int:
    """Every object under a folder of a bucket, deleted. Returns how many."""
    s3, n, token = s3_client(), 0, None
    while True:
        page = s3.list_objects_v2(Bucket=bucket, Prefix=key_prefix, **({"ContinuationToken": token} if token else {}))
        keys = [{"Key": o["Key"]} for o in page.get("Contents", [])]
        if keys:
            s3.delete_objects(Bucket=bucket, Delete={"Objects": keys})
            n += len(keys)
        if not page.get("IsTruncated"):
            return n
        token = page["NextContinuationToken"]


def run_started(context: dg.AssetExecutionContext) -> dt.datetime:
    record = context.instance.get_run_record_by_id(context.run_id)
    return (record.create_timestamp if record else dt.datetime.now(dt.UTC)).astimezone(dt.UTC)


# 1. raw
@dg.multi_asset(
    name="plat_raw",
    specs=[
        dg.AssetSpec(
            key=["plat_raw", table],
            description=f"TPC-H {table}, generated by DuckDB's dbgen: "
            f"s3://data-lab-raw/{FOLDER}/_tpch/sf<scale>/{table}.parquet, shared by every platform",
            group_name=GROUP,
            kinds={"s3", "parquet"},
        )
        for table in TABLES
    ],
    partitions_def=PARTITIONS,
)
def plat_raw(context: dg.AssetExecutionContext):
    # Every platform reads the one shared copy: the buckets copy no file over a few GB server-side (CopyObject
    # is refused, UploadPartCopy not implemented), so per-platform copies stopped at sf100.
    scale = scale_of(context)
    folder = shared(scale)
    s3 = s3_client()
    missing = [t for t in TABLES if not head(s3, raw_bucket(), f"{folder}/{t}.parquet")]
    if missing:
        generate(scale, log=context.log.info)
    for table in TABLES:
        info = head(s3, raw_bucket(), f"{folder}/{table}.parquet")
        yield dg.MaterializeResult(
            asset_key=["plat_raw", table],
            metadata={
                "path": dg.MetadataValue.path(f"s3://{raw_bucket()}/{folder}/{table}.parquet"),
                "bytes": info["ContentLength"] if info else 0,
                "scale": scale,
                "generated": table in missing,
            },
        )


# 2. hot storage, and the export to curated
@dbt_assets(
    manifest=dbt_project.manifest_path,
    select=f"data_lab.{FOLDER}",
    name="plat_dbt_models",
    partitions_def=PARTITIONS,
)
def plat_dbt_models(context: dg.AssetExecutionContext, dbt: DbtCliResource):
    platform, scale = context.partition_key, scale_of(context)
    available = machine.available()
    context.log.info(f"machine: {json.dumps(available)}")
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    started = time.perf_counter()
    started_at = dt.datetime.now(dt.UTC)
    status = "failed"
    invocation = None
    published = None
    catalog = None
    staged = {}
    after_run = {}
    try:
        if platform == "ducklake_local":
            # A new catalog every run: start its data folder empty too, so nothing orphaned piles up.
            catalog = local_catalog()
            for path in (catalog, f"{catalog}.wal"):
                if os.path.exists(path):
                    os.remove(path)
            delete_prefix(curated_bucket(), f"{FOLDER}/ducklake_local/lake/")
        if platform == "duckdb_lake":
            # A full build: a new DuckDB file, and an empty data folder, so no year a run no longer has stays
            # behind (a year's run, var plat_period, would keep the others: macros/plat_lake.sql).
            path = duckdb_lake_path()
            for p in (path, f"{path}.wal"):
                if os.path.exists(p):
                    os.remove(p)
            delete_prefix(curated_bucket(), f"{prefix(platform, scale)}/lake/")
        if platform == "snowflake":
            from data_lab_dagster import snowflake_stage  # the connector is in the platforms dependency group only

            staged["in"] = snowflake_stage.put_raw(platform, scale, log=context.log.info)
        # plat_platform names the platform for the targets two share (macros/plat.sql's plat_platform()).
        dbt_vars = {"plat_scale": scale, "plat_platform": platform}
        invocation = dbt.cli(["build", "--target", TARGETS[platform], "--vars", json.dumps(dbt_vars)], context=context)
        yield from invocation.stream()
        if platform == "snowflake":
            marts = [m.split("_mart_", 1)[1] for m in _marts]
            staged["out"] = snowflake_stage.get_curated(platform, scale, marts, log=context.log.info)
        if platform == "ducklake_iceberg":
            from data_lab_dagster import iceberg  # pyiceberg is in the platforms dependency group only

            published = iceberg.publish(
                schema="plat_iceberg",
                namespace=f"tpch_sf{scale}".replace(".", "_"),
                warehouse=f"s3://{curated_bucket()}/{prefix(platform, scale)}/iceberg",
                log=context.log.info,
            )
        if platform == "duckdb_lake":
            catalog = publish_catalog(scale, log=context.log.info)
        status = "success"
        after_run = _after_run(context, dbt, platform, scale, started_at)
    finally:
        seconds = time.perf_counter() - started
        after = resource.getrusage(resource.RUSAGE_CHILDREN)
        record = {
            "run_id": context.run_id,
            "platform": platform,
            "target": TARGETS[platform],
            "scale": scale,
            "status": status,
            "started": run_started(context).isoformat(),
            # The headline is dbt's own elapsed time (dbt.elapsed_seconds): raw to curated, export included.
            # The Dagster step takes much longer, mostly writing each dbt event to the run history in
            # Neon (7 s of dbt took 254 s of step on a laptop), so it is kept apart as overhead.
            "dagster_step_seconds": round(seconds, 2),
            # Of the dbt process (a ClickHouse server or Snowflake does its work elsewhere): peak memory,
            # and CPU time, which is above `seconds` when dbt's threads or DuckDB's run in parallel.
            "dbt_max_rss_mb": round(after.ru_maxrss / (1024 if os.uname().sysname == "Linux" else 1024**2), 1),
            "dbt_cpu_seconds": round((after.ru_utime - before.ru_utime) + (after.ru_stime - before.ru_stime), 2),
            "machine": available,
            "dbt": _dbt_timings(invocation),
        }
        if staged:
            # Snowflake's copies between the buckets and its internal stages: part of its raw-to-curated time.
            record["stage"] = staged
        if published:
            # Publishing as Iceberg, after dbt: part of this platform's raw-to-curated time.
            record["iceberg"] = published
        if catalog:
            # Uploading the catalog, after dbt: part of this platform's raw-to-curated time.
            record["catalog"] = catalog
        if platform == "duckdb_lake":
            # How its parquet is split, model by model (the column names the grain: *_year, *_month), so runs of
            # different layouts can be told apart.
            record["layout"] = {"partition_by": _partitions()}
        # Measured after the run, outside its time: footprint, reads, re-run, Snowflake's credits.
        record |= after_run
        record["record_version"] = 2
        key = f"{prefix(platform, scale)}/runs/{dt.datetime.now(dt.UTC):%Y%m%dT%H%M%SZ}_{context.run_id[:8]}.json"
        s3_client().put_object(
            Bucket=curated_bucket(), Key=key, Body=json.dumps(record, indent=2), ContentType="application/json"
        )
        dbt_seconds = record["dbt"].get("elapsed_seconds")
        context.log.info(
            f"{platform} sf{scale}: {status}, dbt {dbt_seconds} s, Dagster step {seconds:.1f} s;"
            f" record s3://{curated_bucket()}/{key}"
        )


def _after_run(context, dbt: DbtCliResource, platform: str, scale: str, started_at: dt.datetime) -> dict:
    """What the benchmark measures once the platform's build has passed (measure.py), none of it in the
    raw-to-curated time. Failures here are logged and recorded, not raised: the run's time stands."""
    from data_lab_dagster import measure

    out: dict = {}
    if platform == "snowflake":
        from data_lab_dagster import snowflake_stage

        out["snowflake"] = snowflake_stage.credits(started_at)  # before the reads and the re-run add queries
    for name, fn in (("footprint", measure.footprint), ("reads", measure.reads)):
        try:
            out[name] = fn(platform, scale)
        except Exception as e:  # noqa: BLE001 - record it and go on
            context.log.warning(f"{name} failed: {e}")
            out[name] = {"error": str(e)[:500]}
    try:
        out["rerun"] = _rerun(dbt, platform, scale, context.log.info)
    except Exception as e:  # noqa: BLE001
        context.log.warning(f"rerun failed: {e}")
        out["rerun"] = {"error": str(e)[:500]}
    context.log.info(f"after the run: {json.dumps(out)[:2000]}")
    return out


def _rerun(dbt: DbtCliResource, platform: str, scale: str, log) -> dict:
    """One mart changed: how long until it is curated again. From the kept tables where the platform keeps
    any (just that mart and its tests), from the raw files where it does not (everything it depends on),
    with the same export, copies and publishing as the full run."""
    selector = RERUN_MART if platform in PERSISTENT else f"+{RERUN_MART}"
    dbt_vars = {"plat_scale": scale, "plat_platform": platform}
    t0 = time.perf_counter()
    if platform == "snowflake":
        from data_lab_dagster import snowflake_stage
    # cautious: only the tests whose every parent is rebuilt (not the reconciliation across all marts)
    args = ["build", "--target", TARGETS[platform], "--select", selector, "--indirect-selection", "cautious"]
    args += ["--vars", json.dumps(dbt_vars)]
    invocation = dbt.cli(args, manifest=dbt_project.manifest_path)
    invocation.wait()
    timings = _dbt_timings(invocation)
    extra = 0.0
    if platform == "snowflake":
        extra += snowflake_stage.get_curated(platform, scale, [RERUN_MART.split("_mart_", 1)[1]], log=log)["seconds"]
    if platform == "ducklake_iceberg":
        from data_lab_dagster import iceberg

        extra += iceberg.publish(
            schema="plat_iceberg",
            namespace=f"tpch_sf{scale}".replace(".", "_"),
            warehouse=f"s3://{curated_bucket()}/{prefix(platform, scale)}/iceberg",
            log=log,
            only=[RERUN_MART],
        )["seconds"]
    if platform == "duckdb_lake":
        extra += publish_catalog(scale, log=log)["seconds"]
    seconds = round(timings.get("elapsed_seconds", 0) + extra, 2)
    log(f"rerun ({selector}): {seconds} s")
    return {
        "selector": selector,
        "from": "kept tables" if platform in PERSISTENT else "raw",
        "seconds": seconds,
        "dbt_seconds": timings.get("elapsed_seconds"),
        "extra_seconds": round(extra, 2),
        "nodes": len(timings.get("nodes", {})),
        "wall_seconds": round(time.perf_counter() - t0, 2),
    }


def _partitions() -> dict:
    """duckdb_lake's partition column per model, from the dbt manifest (plat_partition_by in _plat_models.yml)."""
    nodes = json.loads(dbt_project.manifest_path.read_text())["nodes"].values()
    return {
        n["name"]: n["config"]["plat_partition_by"]
        for n in nodes
        if n["resource_type"] == "model" and n["config"].get("plat_partition_by")
    }


def _dbt_timings(invocation) -> dict:
    """Seconds per node from dbt's run_results.json, and the sum per kind (model, test, hook)."""
    if invocation is None:
        return {}
    try:
        results = invocation.get_artifact("run_results.json")
    except Exception:  # dbt may have died before writing it
        return {}
    nodes = {
        r["unique_id"]: {"status": r["status"], "seconds": round(r["execution_time"], 3)} for r in results["results"]
    }
    by_kind: dict[str, float] = {}
    for unique_id, node in nodes.items():
        kind = unique_id.split(".", 1)[0]
        by_kind[kind] = round(by_kind.get(kind, 0) + node["seconds"], 3)
    return {"elapsed_seconds": round(results.get("elapsed_time", 0), 2), "seconds_by_kind": by_kind, "nodes": nodes}


# 3. curated
_marts = sorted(
    n["name"]
    for n in json.loads(dbt_project.manifest_path.read_text())["nodes"].values()
    if n["resource_type"] == "model" and n["fqn"][1:3] == [FOLDER, "mart"]
)


@dg.multi_asset(
    name="plat_curated",
    specs=[
        dg.AssetSpec(
            key=["plat_curated", model.split("_mart_", 1)[1]],
            deps=[get_asset_key_for_model([plat_dbt_models], model)],
            description=f"{model} as parquet: "
            f"s3://data-lab-curated/{FOLDER}/<platform>/tpch/sf<scale>/mart/{model.split('_mart_', 1)[1]}.parquet",
            group_name=GROUP,
            kinds={"s3", "parquet"},
        )
        for model in _marts
    ],
    partitions_def=PARTITIONS,
)
def plat_curated(context: dg.AssetExecutionContext):
    platform, scale = context.partition_key, scale_of(context)
    since = run_started(context)
    s3, con = s3_client(), duckdb_s3()
    for model in _marts:
        name = model.split("_mart_", 1)[1]
        key = f"{prefix(platform, scale)}/mart/{name}.parquet"
        info = head(s3, curated_bucket(), key)
        if not info or info["LastModified"] < since:
            raise dg.Failure(f"s3://{curated_bucket()}/{key} was not written by this run")
        path = f"s3://{curated_bucket()}/{key}"
        rows = con.execute("select sum(num_rows) from parquet_file_metadata(?)", [path]).fetchone()[0]
        yield dg.MaterializeResult(
            asset_key=["plat_curated", name],
            metadata={
                "path": dg.MetadataValue.path(path),
                "dagster/row_count": int(rows),
                "bytes": info["ContentLength"],
                "scale": scale,
            },
        )


assets = [plat_raw, plat_dbt_models, plat_curated]

job = dg.define_asset_job(
    "data_platforms_job",
    selection=dg.AssetSelection.assets(*assets),
    partitions_def=PARTITIONS,
    description="The data platforms benchmark: generate TPC-H raw files, build and test them on one platform "
    "(the partition), export the marts to parquet. Tag `scale` sets the TPC-H scale factor (default 1).",
)
