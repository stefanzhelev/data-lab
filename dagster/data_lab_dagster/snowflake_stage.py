"""Snowflake's way in and out of the Hugging Face buckets: internal stages (platforms.py, platform snowflake).

Snowflake reads and writes S3-compatible storage only at endpoints its support has enabled, and the Hugging
Face one is not ("Endpoint ... not allowed"). So the cold storage stays the buckets, and the run copies
through Snowflake's own internal stages, in the same container:

    in   each raw parquet file from the shared s3://<raw>/data-platforms/_tpch/sf<scale>/<table>.parquet,
         PUT to @plat_raw/<prefix>/, then
         loaded with COPY INTO a table typed from the file's own schema, PUBLIC.RAW_<TABLE>, which the
         staging models read (macros/plat.sql's snowflake__plat_raw)
    out  each mart, which dbt's on-run-end has COPied to @plat_curated/<prefix>/mart/<mart>.parquet,
         fetched with GET and uploaded to s3://<curated>/<prefix>/mart/<mart>.parquet

Both are timed, and count in Snowflake's time from raw to curated. The warehouse's size is
PLATFORMS_SNOWFLAKE_SIZE (default XSMALL), set at the start of the run; credits() estimates what a run used.
"""

import base64
import datetime as dt
import os
import tempfile
import time
from pathlib import Path

import snowflake.connector

from data_lab_dagster.platforms import TABLES, curated_bucket, prefix, raw_bucket, s3_client, shared

DATABASE, SCHEMA, WAREHOUSE, ROLE = "DATA_LAB_PLATFORMS", "PUBLIC", "PLATFORMS_WH", "PLATFORMS"
THREADS = 4  # PUT and GET's parallel transfers, as dbt's threads
CREDITS_PER_HOUR = {"XSMALL": 1, "SMALL": 2, "MEDIUM": 4, "LARGE": 8}
AUTO_SUSPEND_SECONDS = 60  # the warehouse's auto_suspend (data-platforms/README.md): billed after the last query


def size() -> str:
    s = os.environ.get("PLATFORMS_SNOWFLAKE_SIZE", "XSMALL").upper().replace("-", "")
    if s not in CREDITS_PER_HOUR:
        raise ValueError(f"PLATFORMS_SNOWFLAKE_SIZE must be one of {', '.join(CREDITS_PER_HOUR)}, got {s}")
    return s


def connect():
    """As dbt's snowflake target connects (profiles.yml): the service user, by key pair."""
    return snowflake.connector.connect(
        account=os.environ["SNOWFLAKE_ACCOUNT"],
        user=os.environ["SNOWFLAKE_USER"],
        private_key=base64.b64decode(os.environ["SNOWFLAKE_PRIVATE_KEY"]),
        role=ROLE,
        warehouse=WAREHOUSE,
        database=DATABASE,
        schema=SCHEMA,
    )


def setup(cur) -> None:
    """The stages, the parquet format, and the warehouse's size for this run."""
    cur.execute(f"create stage if not exists {DATABASE}.{SCHEMA}.plat_raw")
    cur.execute(f"create stage if not exists {DATABASE}.{SCHEMA}.plat_curated")
    cur.execute(f"create file format if not exists {DATABASE}.{SCHEMA}.plat_parquet type = parquet")
    cur.execute(f"alter warehouse {WAREHOUSE} set warehouse_size = {size()}")


def put_raw(platform: str, scale: str, log=print) -> dict:
    """The raw files from the bucket into @plat_raw, then loaded into typed tables with COPY INTO."""
    started = time.perf_counter()
    folder = prefix(platform, scale)
    s3 = s3_client()
    total = 0
    with connect() as con, con.cursor() as cur, tempfile.TemporaryDirectory() as tmp:
        setup(cur)
        cur.execute(f"remove @{DATABASE}.{SCHEMA}.plat_raw/{folder}/")
        for table in TABLES:
            local = Path(tmp) / f"{table}.parquet"
            s3.download_file(raw_bucket(), f"{shared(scale)}/{table}.parquet", str(local))
            total += local.stat().st_size
            cur.execute(
                f"put 'file://{local}' @{DATABASE}.{SCHEMA}.plat_raw/{folder}/"
                f" auto_compress = false overwrite = true parallel = {THREADS}"
            )
            local.unlink()  # the container's disk is small next to sf100's files
        put_seconds = round(time.perf_counter() - started, 2)
        for table in TABLES:
            staged = f"@{DATABASE}.{SCHEMA}.plat_raw/{folder}/{table}.parquet"
            raw = f"{DATABASE}.{SCHEMA}.raw_{table}"
            cur.execute(
                f"create or replace table {raw} using template (select array_agg(object_construct(*))"
                f" from table(infer_schema(location => '{staged}',"
                f" file_format => '{DATABASE}.{SCHEMA}.plat_parquet', ignore_case => true)))"
            )
            cur.execute(
                f"copy into {raw} from {staged} file_format = (format_name = '{DATABASE}.{SCHEMA}.plat_parquet')"
                " match_by_column_name = case_insensitive"
            )
    seconds = round(time.perf_counter() - started, 2)
    log(f"snowflake: {len(TABLES)} raw files ({total / 1e6:.0f} MB) staged in {put_seconds} s, loaded in {seconds} s")
    return {"seconds": seconds, "put_seconds": put_seconds, "files": len(TABLES), "bytes": total, "load": "copy_into"}


def get_curated(platform: str, scale: str, marts: list[str], log=print) -> dict:
    """The marts dbt unloaded to @plat_curated, out to the curated bucket."""
    started = time.perf_counter()
    folder = f"{prefix(platform, scale)}/mart"
    s3 = s3_client()
    total = 0
    with connect() as con, con.cursor() as cur, tempfile.TemporaryDirectory() as tmp:
        for mart in marts:
            cur.execute(
                f"get @{DATABASE}.{SCHEMA}.plat_curated/{folder}/{mart}.parquet 'file://{tmp}/' parallel = {THREADS}"
            )
            local = Path(tmp) / f"{mart}.parquet"
            if not local.exists():
                raise RuntimeError(f"@plat_curated/{folder}/{mart}.parquet was not unloaded")
            total += local.stat().st_size
            s3.upload_file(str(local), curated_bucket(), f"{folder}/{mart}.parquet")
    seconds = round(time.perf_counter() - started, 2)
    log(f"snowflake: {len(marts)} marts ({total / 1e6:.1f} MB) from @plat_curated to the bucket in {seconds} s")
    return {"seconds": seconds, "files": len(marts), "bytes": total}


def credits(since: dt.datetime) -> dict:
    """What the run cost in warehouse time: from its first query to its last, plus the auto-suspend minute
    the warehouse stays up after it (Snowflake bills per second while it runs, at least 60 s per resume).
    An estimate from the query history; Snowflake's own metering is hourly."""
    with connect() as con, con.cursor() as cur:
        cur.execute(
            "select min(start_time), max(end_time), count(*) from table(information_schema.query_history_by_warehouse("
            f"warehouse_name => '{WAREHOUSE}', end_time_range_start => to_timestamp_ltz(%s), result_limit => 10000))"
            " where warehouse_size is not null",
            (since.isoformat(),),
        )
        first, last, queries = cur.fetchone()
    if not first:
        return {"size": size(), "queries": 0, "seconds": 0, "credits": 0.0}
    seconds = (last - first).total_seconds() + AUTO_SUSPEND_SECONDS
    return {
        "size": size(),
        "queries": queries,
        "seconds": round(seconds, 1),
        "credits": round(seconds / 3600 * CREDITS_PER_HOUR[size()], 4),
    }
