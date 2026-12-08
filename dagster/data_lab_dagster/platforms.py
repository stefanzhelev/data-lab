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
}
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


def s3_client():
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
        ),
    )


def head(s3, bucket: str, key: str) -> dict | None:
    try:
        return s3.head_object(Bucket=bucket, Key=key)
    except ClientError as e:
        if e.response["Error"]["Code"] in ("404", "NoSuchKey", "NotFound"):
            return None
        raise


def duckdb_s3() -> duckdb.DuckDBPyConnection:
    """An in-memory DuckDB that reads and writes both buckets."""
    con = duckdb.connect()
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
            f"s3://data-lab-raw/{FOLDER}/<platform>/tpch/sf<scale>/{table}.parquet",
            group_name=GROUP,
            kinds={"s3", "parquet"},
        )
        for table in TABLES
    ],
    partitions_def=PARTITIONS,
)
def plat_raw(context: dg.AssetExecutionContext):
    platform, scale = context.partition_key, scale_of(context)
    folder = prefix(platform, scale)
    s3 = s3_client()
    missing = [t for t in TABLES if not head(s3, raw_bucket(), f"{folder}/{t}.parquet")]
    if missing:
        context.log.info(f"generating TPC-H sf{scale} for {platform}: {', '.join(missing)}")
        con = duckdb_s3()
        con.execute("install tpch; load tpch")
        con.execute(f"call dbgen(sf = {float(scale)})")
        for table in missing:
            path = f"s3://{raw_bucket()}/{folder}/{table}.parquet"
            con.execute(f"copy {table} to '{path}' (format parquet, compression zstd)")
            context.log.info(f"wrote {path}")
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
    status = "failed"
    invocation = None
    published = None
    staged = {}
    try:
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
        status = "success"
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
        key = f"{prefix(platform, scale)}/runs/{dt.datetime.now(dt.UTC):%Y%m%dT%H%M%SZ}_{context.run_id[:8]}.json"
        s3_client().put_object(
            Bucket=curated_bucket(), Key=key, Body=json.dumps(record, indent=2), ContentType="application/json"
        )
        dbt_seconds = record["dbt"].get("elapsed_seconds")
        context.log.info(
            f"{platform} sf{scale}: {status}, dbt {dbt_seconds} s, Dagster step {seconds:.1f} s;"
            f" record s3://{curated_bucket()}/{key}"
        )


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
