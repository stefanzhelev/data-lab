"""Snowflake's way in and out of the Hugging Face buckets: internal stages (platforms.py, platform snowflake).

Snowflake reads and writes S3-compatible storage only at endpoints its support has enabled, and the Hugging
Face one is not ("Endpoint ... not allowed"). So the cold storage stays the buckets, and the run copies
through Snowflake's own internal stages, in the same container:

    in   each raw parquet file from s3://<raw>/<prefix>/<table>.parquet, PUT to @plat_raw/<prefix>/, where
         the staging models read it (macros/plat.sql's snowflake__plat_raw)
    out  each mart, which dbt's on-run-end has COPied to @plat_curated/<prefix>/mart/<mart>.parquet,
         fetched with GET and uploaded to s3://<curated>/<prefix>/mart/<mart>.parquet

Both are timed, and count in Snowflake's time from raw to curated.
"""

import base64
import os
import tempfile
import time
from pathlib import Path

import snowflake.connector

from data_lab_dagster.platforms import TABLES, curated_bucket, prefix, raw_bucket, s3_client

DATABASE, SCHEMA, WAREHOUSE, ROLE = "DATA_LAB_PLATFORMS", "PUBLIC", "PLATFORMS_WH", "PLATFORMS"
THREADS = 4  # PUT and GET's parallel transfers, as dbt's threads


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
    """The stages and the parquet format the models read with; nothing if they are there."""
    cur.execute(f"create stage if not exists {DATABASE}.{SCHEMA}.plat_raw")
    cur.execute(f"create stage if not exists {DATABASE}.{SCHEMA}.plat_curated")
    cur.execute(f"create file format if not exists {DATABASE}.{SCHEMA}.plat_parquet type = parquet")


def put_raw(platform: str, scale: str, log=print) -> dict:
    """The raw files from the bucket into @plat_raw, replacing what a last run left there."""
    started = time.perf_counter()
    folder = prefix(platform, scale)
    s3 = s3_client()
    total = 0
    with connect() as con, con.cursor() as cur, tempfile.TemporaryDirectory() as tmp:
        setup(cur)
        cur.execute(f"remove @{DATABASE}.{SCHEMA}.plat_raw/{folder}/")
        for table in TABLES:
            local = Path(tmp) / f"{table}.parquet"
            s3.download_file(raw_bucket(), f"{folder}/{table}.parquet", str(local))
            total += local.stat().st_size
            cur.execute(
                f"put 'file://{local}' @{DATABASE}.{SCHEMA}.plat_raw/{folder}/"
                f" auto_compress = false overwrite = true parallel = {THREADS}"
            )
    seconds = round(time.perf_counter() - started, 2)
    log(f"snowflake: {len(TABLES)} raw files ({total / 1e6:.0f} MB) into @plat_raw in {seconds} s")
    return {"seconds": seconds, "files": len(TABLES), "bytes": total}


def get_curated(platform: str, scale: str, marts: list[str], log=print) -> dict:
    """The marts dbt unloaded to @plat_curated, out to the curated bucket."""
    started = time.perf_counter()
    folder = f"{prefix(platform, scale)}/mart"
    s3 = s3_client()
    total = 0
    with connect() as con, con.cursor() as cur, tempfile.TemporaryDirectory() as tmp:
        cur.execute(f"get @{DATABASE}.{SCHEMA}.plat_curated/{folder}/ 'file://{tmp}/' parallel = {THREADS}")
        for mart in marts:
            local = Path(tmp) / f"{mart}.parquet"
            if not local.exists():
                raise RuntimeError(f"@plat_curated/{folder}/{mart}.parquet was not unloaded")
            total += local.stat().st_size
            s3.upload_file(str(local), curated_bucket(), f"{folder}/{mart}.parquet")
    seconds = round(time.perf_counter() - started, 2)
    log(f"snowflake: {len(marts)} marts ({total / 1e6:.1f} MB) from @plat_curated to the bucket in {seconds} s")
    return {"seconds": seconds, "files": len(marts), "bytes": total}
