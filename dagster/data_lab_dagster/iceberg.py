"""Publish one schema of the DuckLake as Iceberg tables, metadata only: the data platforms benchmark's
ducklake_iceberg platform (platforms.py).

DuckLake stays the writer. For each of its tables in the schema, an Iceberg table of the same name lists
the same parquet files: nothing is copied, only Iceberg's metadata is written. That works because the
DuckLake files carry the parquet field ids Iceberg would give the same columns (1, 2, ... in order), which
this checks rather than assumes. Two more things have to be true, and are checked: no table has deletes
(DuckLake delete files; rebuilding a dbt table writes new files and none), and every row is in a file:
DuckLake keeps a small table's rows in its catalog instead, unless inlining is off for the schema, as dbt
turns it off for plat_iceberg (macros/plat.sql's plat_setup()).

    catalog   an Iceberg SQL catalog (the JDBC catalog's tables, so Spark, Trino or PyIceberg read it) in
              the Postgres schema `iceberg` of the DuckLake's own database (DUCKLAKE_DB_*)
    metadata  s3://<curated>/data-platforms/ducklake_iceberg/tpch/sf<scale>/iceberg/<namespace>.db/<table>/
    data      DuckLake's own files: s3://<curated>/lake/<schema>/<table>/

Each publish is one Iceberg snapshot per table that replaces the files of the last one, so Iceberg keeps
its own history next to DuckLake's.
"""

import os
import time
import urllib.parse
from concurrent.futures import ThreadPoolExecutor

import pyarrow.fs
import pyarrow.parquet as pq
import sqlalchemy
from pyiceberg.catalog.sql import SqlCatalog
from pyiceberg.expressions import AlwaysTrue

from data_lab_dagster.platforms import duckdb_s3

PG_SCHEMA = "iceberg"
THREADS = 4  # as dbt's threads in profiles.yml


def _pg_url() -> str:
    user = urllib.parse.quote(os.environ["DUCKLAKE_DB_USERNAME"], safe="")
    password = urllib.parse.quote(os.environ["DUCKLAKE_DB_PASSWORD"], safe="")
    # Neon's pooler (PgBouncer) refuses the search_path startup option: connect to the database directly.
    host = os.environ["DUCKLAKE_DB_HOST"].replace("-pooler.", ".")
    name = os.environ.get("DUCKLAKE_DB_NAME", "ducklake")
    return f"postgresql+psycopg2://{user}:{password}@{host}:5432/{name}?sslmode=require&options=-csearch_path%3D{PG_SCHEMA}"


def _s3_props() -> dict:
    return {
        "s3.endpoint": os.environ["DATALAB_S3_ENDPOINT"],
        "s3.access-key-id": os.environ["DATALAB_S3_ACCESS_KEY"],
        "s3.secret-access-key": os.environ["DATALAB_S3_SECRET_ACCESS_KEY"],
        "s3.region": os.environ.get("DATALAB_S3_REGION", "us-east-1"),
        "s3.force-virtual-addressing": "false",
    }


def _s3_fs() -> pyarrow.fs.S3FileSystem:
    endpoint = os.environ["DATALAB_S3_ENDPOINT"]
    return pyarrow.fs.S3FileSystem(
        endpoint_override=endpoint.removeprefix("https://").removeprefix("http://"),
        scheme="http" if endpoint.startswith("http://") else "https",
        access_key=os.environ["DATALAB_S3_ACCESS_KEY"],
        secret_key=os.environ["DATALAB_S3_SECRET_ACCESS_KEY"],
        region=os.environ.get("DATALAB_S3_REGION", "us-east-1"),
        force_virtual_addressing=False,
    )


def catalog(warehouse: str) -> SqlCatalog:
    """The Iceberg catalog, with new tables under `warehouse` (an s3:// folder)."""
    engine = sqlalchemy.create_engine(_pg_url().replace(f"&options=-csearch_path%3D{PG_SCHEMA}", ""))
    with engine.begin() as conn:
        conn.execute(sqlalchemy.text(f"create schema if not exists {PG_SCHEMA}"))
    engine.dispose()
    return SqlCatalog("data_lab", uri=_pg_url(), warehouse=warehouse, **_s3_props())


def _ducklake():
    """DuckDB with the one DuckLake attached as `lake` (as dbt's lake target attaches it)."""
    con = duckdb_s3()
    con.execute("install ducklake; install postgres; load ducklake; load postgres")
    con.execute(
        "create secret neon_ducklake (type postgres, host ?, port 5432, database ?, user ?, password ?)",
        [
            os.environ["DUCKLAKE_DB_HOST"],
            os.environ.get("DUCKLAKE_DB_NAME", "ducklake"),
            os.environ["DUCKLAKE_DB_USERNAME"],
            os.environ["DUCKLAKE_DB_PASSWORD"],
        ],
    )
    con.execute("attach 'ducklake:postgres:' as lake (metadata_schema 'lake', meta_secret neon_ducklake)")
    return con


def publish(schema: str, namespace: str, warehouse: str, log=print, only: list[str] | None = None) -> dict:
    """Every table of the DuckLake schema (or `only` these), as an Iceberg table in `namespace`."""
    started = time.perf_counter()
    con = _ducklake()
    tables = [
        r[0]
        for r in con.execute(
            "select table_name from duckdb_tables() where database_name = 'lake' and schema_name = ? order by 1",
            [schema],
        ).fetchall()
    ]
    if only:
        tables = [t for t in tables if t in only]
    if not tables:
        raise RuntimeError(f"no tables in the DuckLake schema {schema}")
    cat = catalog(warehouse)
    cat.create_namespace_if_not_exists(namespace)
    fs = _s3_fs()

    def one(table: str) -> dict:
        t0 = time.perf_counter()
        cur = con.cursor()  # a DuckDB connection is not shared between threads; its cursors are separate
        files = cur.execute(
            "select data_file, delete_file from ducklake_list_files('lake', ?, schema => ?)", [table, schema]
        ).fetchall()
        if any(delete for _, delete in files):
            raise RuntimeError(f"lake.{schema}.{table} has delete files: rewrite it before publishing")
        paths = [data for data, _ in files]
        if not paths:
            raise RuntimeError(f"lake.{schema}.{table} has no files: its rows are inlined in the catalog")
        rows = cur.execute(f'select count(*) from lake."{schema}"."{table}"').fetchone()[0]
        # The first file's schema, field ids included: Iceberg's columns get the same ids, or nothing matches.
        with fs.open_input_file(paths[0].removeprefix("s3://")) as f:
            arrow_schema = pq.read_schema(f)
        ident = (namespace, table)
        if cat.table_exists(ident):
            iceberg = cat.load_table(ident)
            if [(c.field_id, c.name) for c in iceberg.schema().fields] != _ids(arrow_schema):
                cat.drop_table(ident)
                iceberg = cat.create_table(ident, schema=arrow_schema)
        else:
            iceberg = cat.create_table(ident, schema=arrow_schema)
        if [(c.field_id, c.name) for c in iceberg.schema().fields] != _ids(arrow_schema):
            raise RuntimeError(f"{table}: Iceberg's field ids differ from the DuckLake files'")
        with iceberg.transaction() as tx:
            if iceberg.current_snapshot() is not None:
                tx.delete(AlwaysTrue())
            tx.add_files(paths, check_duplicate_files=False)
        snapshot = iceberg.refresh().current_snapshot()
        published = int(snapshot.summary["total-records"])
        if published != rows:
            raise RuntimeError(f"{table}: Iceberg has {published} rows, DuckLake {rows} (some inlined?)")
        log(f"iceberg {namespace}.{table}: {len(paths)} file(s), {rows} rows, {iceberg.metadata_location}")
        return {"files": len(paths), "rows": rows, "seconds": round(time.perf_counter() - t0, 2)}

    # Each table is a few round trips to the catalog and S3, whatever its size: as many at a time as dbt's
    # threads (profiles.yml), so the publish runs on the same terms as the build before it.
    with ThreadPoolExecutor(max_workers=THREADS) as pool:
        done = dict(zip(tables, pool.map(one, tables), strict=True))
    return {
        "seconds": round(time.perf_counter() - started, 2),
        "threads": THREADS,
        "namespace": namespace,
        "warehouse": warehouse,
        "tables": done,
    }


def _ids(arrow_schema) -> list[tuple[int, str]]:
    return [(int(f.metadata[b"PARQUET:field_id"]), f.name) for f in arrow_schema]
