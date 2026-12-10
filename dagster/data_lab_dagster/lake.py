"""The sources' lake: DuckDB with its data in S3, the design the data platforms benchmark measured as duckdb_lake.

Every model of every source is parquet in s3://<curated>/<folder>/lake/<model>/ and a view over it in one
DuckDB file that holds nothing else, the lake's catalog, at s3://<curated>/catalog/lake.duckdb, a schema per
source (dbt/macros/duckdb_lake.sql, dbt target prod). Readers attach the catalog read only:

    attach 's3://data-lab-curated/catalog/lake.duckdb' as lake (read_only);
    select * from lake.aei.aei_mart_global_trends;

A source's lake step pulls the catalog, drops that source's schema from it (so a model taken out of the
project leaves no view behind), lets dbt build the source's views again, and pushes the file back: one PUT,
the run's commit. Two pipelines pushing at once would each push their own copy, the second dropping the
first's change; the Dagster workflow runs one at a time (concurrency in .github/workflows/dagster.yml), and a
lost change comes back with that source's next run. The catalog has no backup: every view comes from the dbt
project, so a lost catalog is rebuilt by running each source's job.
"""

import os
import time

import duckdb

from data_lab_dagster.s3 import curated_bucket, head, s3_client

CATALOG_KEY = "catalog/lake.duckdb"  # in the curated bucket
DBT_TARGET = "prod"


def local_path() -> str:
    """The catalog while dbt builds it: DUCKDB_LAKE_PATH (dbt's prod target reads it), dbt/target/lake.duckdb
    by default. Set in the environment here, absolute, so the dbt process opens the same file."""
    if not os.environ.get("DUCKDB_LAKE_PATH"):
        from data_lab_dagster.pipeline import DBT_DIR

        (DBT_DIR / "target").mkdir(exist_ok=True)
        os.environ["DUCKDB_LAKE_PATH"] = str(DBT_DIR / "target" / "lake.duckdb")
    return os.environ["DUCKDB_LAKE_PATH"]


def url() -> str:
    return f"s3://{curated_bucket()}/{CATALOG_KEY}"


def pull(drop_schema: str | None = None, log=print) -> bool:
    """The catalog from S3 into local_path(), replacing any local copy; without one in S3 (the first run),
    no file, and dbt starts a new one. With drop_schema, that schema is dropped from the copy, for the build
    to create again. Returns whether there was a catalog in S3."""
    path = local_path()
    for p in (path, f"{path}.wal"):
        if os.path.exists(p):
            os.remove(p)
    s3 = s3_client()
    found = head(s3, curated_bucket(), CATALOG_KEY) is not None
    if found:
        s3.download_file(curated_bucket(), CATALOG_KEY, path)
        log(f"catalog {url()}: {os.path.getsize(path)} bytes")
    else:
        log(f"no catalog at {url()} yet: the build starts one")
    if found and drop_schema:
        with duckdb.connect(path) as con:
            con.execute(f'drop schema if exists "{drop_schema}" cascade')
    return found


def push(log=print) -> dict:
    """local_path() uploaded over the catalog readers attach: the run's commit. Opened and closed first, so
    anything left in its write-ahead log is in the file."""
    path = local_path()
    with duckdb.connect(path) as con:
        con.execute("checkpoint")
        views = con.execute("select count(*) from duckdb_views() where not internal").fetchone()[0]
    t0 = time.perf_counter()
    s3_client().upload_file(path, curated_bucket(), CATALOG_KEY)
    seconds = round(time.perf_counter() - t0, 2)
    size = os.path.getsize(path)
    log(f"catalog {url()}: {views} views, {size} bytes, uploaded in {seconds} s")
    return {"views": views, "bytes": size, "seconds": seconds}
