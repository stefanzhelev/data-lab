"""What the data platforms benchmark measures after a platform's build (platforms.py), besides its time:

footprint(platform, scale)   what the platform keeps after the run, in bytes: its tables as they stand, and
                             its own metadata files. History comes on top: DuckLake and Iceberg keep every
                             rebuilt table's old files until their snapshots expire, so each full run adds
                             about its tables' size again; Snowflake keeps a day of Time Travel
reads(platform, scale)       four TPC-H queries (Q1, Q3, Q5, Q6, on the staging tables' names) against the
                             tables it keeps, each timed on its first run: a reader's first look

Platforms that keep nothing (DuckDB in memory, ClickHouse here) keep 0 bytes and have nothing to read.
"""

import os
import time

from data_lab_dagster.platforms import (
    curated_bucket,
    duckdb_lake_catalog,
    duckdb_s3,
    head,
    local_catalog,
    prefix,
    s3_client,
)

KEEPS = {
    "ducklake": "plat",
    "ducklake_iceberg": "plat_iceberg",
    "ducklake_local": "plat",
    "snowflake": "PLAT",
    "duckdb_lake": "plat",
}

# TPC-H's Q1, Q3, Q5 and Q6 on the staging tables (models/data-platforms/staging/), in SQL both DuckDB and
# Snowflake run. {t} is a table's name, as each reader spells it.
QUERIES = {
    "q1_pricing_summary": """
        select return_flag, line_status, sum(quantity) as sum_qty, sum(extended_price) as sum_base_price,
            sum(extended_price * (1 - discount)) as sum_disc_price, avg(discount) as avg_disc, count(*) as count_order
        from {lineitem} where ship_date <= date '1998-09-02'
        group by return_flag, line_status order by return_flag, line_status""",
    "q3_shipping_priority": """
        select l.order_key, sum(l.extended_price * (1 - l.discount)) as order_revenue, o.order_date
        from {customer} as c
        join {orders} as o on o.customer_key = c.customer_key
        join {lineitem} as l on l.order_key = o.order_key
        where c.market_segment = 'BUILDING' and o.order_date < date '1995-03-15' and l.ship_date > date '1995-03-15'
        group by l.order_key, o.order_date order by order_revenue desc, o.order_date limit 10""",
    "q5_local_supplier_volume": """
        select n.nation, sum(l.extended_price * (1 - l.discount)) as nation_revenue
        from {customer} as c
        join {orders} as o on o.customer_key = c.customer_key
        join {lineitem} as l on l.order_key = o.order_key
        join {supplier} as s on s.supplier_key = l.supplier_key and s.nation_key = c.nation_key
        join {nation} as n on n.nation_key = s.nation_key
        join {region} as r on r.region_key = n.region_key
        where r.region = 'ASIA' and o.order_date >= date '1994-01-01' and o.order_date < date '1995-01-01'
        group by n.nation order by nation_revenue desc""",
    "q6_forecast_revenue_change": """
        select sum(extended_price * discount) as revenue_change
        from {lineitem}
        where ship_date >= date '1994-01-01' and ship_date < date '1995-01-01'
            and discount between 0.05 and 0.07 and quantity < 24""",
}
TABLES = ["lineitem", "orders", "customer", "supplier", "nation", "region"]
READ_THREADS = 4


def _bytes_under(bucket: str, key_prefix: str) -> tuple[int, int]:
    """Files and bytes under a folder of a bucket."""
    s3, files, total, token = s3_client(), 0, 0, None
    while True:
        kw = {"Bucket": bucket, "Prefix": key_prefix, **({"ContinuationToken": token} if token else {})}
        page = s3.list_objects_v2(**kw)
        for o in page.get("Contents", []):
            files, total = files + 1, total + o["Size"]
        if not page.get("IsTruncated"):
            return files, total
        token = page["NextContinuationToken"]


def _lake(platform: str):
    """DuckDB with the platform's DuckLake attached as `lake`: the Neon catalog, or the run's local one."""
    if platform == "ducklake_local":
        con = duckdb_s3()
        con.execute("install ducklake; load ducklake")
        con.execute(f"attach 'ducklake:{local_catalog()}' as lake (read_only)")
        return con
    from data_lab_dagster import iceberg

    return iceberg._ducklake()


def footprint(platform: str, scale: str) -> dict:
    """What the platform keeps, after this run."""
    if platform not in KEEPS:
        return {"tables_bytes": 0, "kept_bytes": 0}
    if platform == "snowflake":
        from data_lab_dagster import snowflake_stage

        with snowflake_stage.connect() as con, con.cursor() as cur:
            cur.execute(
                "select table_schema, count(*), sum(bytes) from information_schema.tables"
                " where table_schema in ('PLAT', 'PUBLIC') and table_type = 'BASE TABLE' group by 1"
            )
            by = {schema: (n, int(b or 0)) for schema, n, b in cur.fetchall()}
        models, raw = by.get("PLAT", (0, 0)), by.get("PUBLIC", (0, 0))
        # Its tables, and the typed raw tables it loads (PUBLIC.RAW_*); Time Travel's day of history is
        # Snowflake's to keep (TABLE_STORAGE_METRICS, a few hours behind), not counted here.
        return {
            "tables_bytes": models[1],
            "raw_tables_bytes": raw[1],
            "kept_bytes": models[1] + raw[1],
        }
    if platform == "duckdb_lake":
        # Its parquet (one copy, replaced in place: no history to add), and the catalog file of views.
        files, data = _bytes_under(curated_bucket(), f"{prefix(platform, scale)}/lake/")
        info = head(s3_client(), curated_bucket(), duckdb_lake_catalog(scale))
        catalog = info["ContentLength"] if info else 0
        return {"tables_bytes": data, "files": files, "catalog_bytes": catalog, "kept_bytes": data + catalog}
    schema = KEEPS[platform]
    con = _lake(platform)
    tables = [
        r[0]
        for r in con.execute(
            "select table_name from duckdb_tables() where database_name = 'lake' and schema_name = ?", [schema]
        ).fetchall()
    ]
    current = 0
    for t in tables:
        sql = "select coalesce(sum(data_file_size_bytes), 0) from ducklake_list_files('lake', ?, schema => ?)"
        current += con.execute(sql, [t, schema]).fetchone()[0]
    result = {"tables_bytes": int(current), "kept_bytes": int(current), "tables": len(tables)}
    if platform == "ducklake_iceberg":
        meta_files, meta = _bytes_under(curated_bucket(), f"{prefix(platform, scale)}/iceberg/")
        result |= {"iceberg_metadata_bytes": meta, "iceberg_metadata_files": meta_files}
        result["kept_bytes"] += meta
    if platform == "ducklake_local":
        path = local_catalog()
        result["catalog_bytes"] = os.path.getsize(path) if os.path.exists(path) else None
    return result


def reads(platform: str, scale: str) -> dict | None:
    """The four queries against the tables the platform keeps, each timed on its first run."""
    if platform not in KEEPS:
        return None
    seconds = {}
    if platform == "snowflake":
        from data_lab_dagster import snowflake_stage

        names = {t: f"PLAT.PLAT_STG_{t.upper()}" for t in TABLES}
        with snowflake_stage.connect() as con, con.cursor() as cur:
            cur.execute("alter session set use_cached_result = false")  # time the query, not the result cache
            for name, sql in QUERIES.items():
                t0 = time.perf_counter()
                cur.execute(sql.format(**names)).fetchall()
                seconds[name] = round(time.perf_counter() - t0, 2)
        return {"reader": "Snowflake", "seconds": seconds, "total_seconds": round(sum(seconds.values()), 2)}
    if platform == "ducklake_iceberg":
        # An Iceberg reader: DuckDB's iceberg extension on each table's current metadata, from the Iceberg
        # catalog, not through DuckLake.
        from data_lab_dagster import iceberg

        cat = iceberg.catalog(f"s3://{curated_bucket()}/{prefix(platform, scale)}/iceberg")
        namespace = f"tpch_sf{scale}".replace(".", "_")
        con = duckdb_s3()
        con.execute("install iceberg; load iceberg")
        names = {}
        for t in TABLES:
            location = cat.load_table((namespace, f"plat_stg_{t}")).metadata_location
            names[t] = f"iceberg_scan('{location}')"
        reader = "DuckDB's Iceberg reader"
    elif platform == "duckdb_lake":
        # A reader's DuckDB: the catalog attached from S3, read only, as anyone with the bucket's keys would.
        con = duckdb_s3()
        con.execute(f"attach 's3://{curated_bucket()}/{duckdb_lake_catalog(scale)}' as lake (read_only)")
        names = {t: f"lake.plat.plat_stg_{t}" for t in TABLES}
        reader = "DuckDB, through the catalog file"
    else:
        con = _lake(platform)
        names = {t: f"lake.plat.plat_stg_{t}" for t in TABLES}
        reader = "DuckDB, through DuckLake"
    # Four threads, as dbt's: with DuckDB's default (one per CPU), the sf10 scans' parallel requests had the
    # Hugging Face buckets throttle them (503 SlowDown) past every retry. The first sf1 runs read with eight.
    con.execute(f"set threads = {READ_THREADS}")
    for name, sql in QUERIES.items():
        t0 = time.perf_counter()
        con.execute(sql.format(**names)).fetchall()
        seconds[name] = round(time.perf_counter() - t0, 2)
    return {
        "reader": reader,
        "threads": READ_THREADS,
        "seconds": seconds,
        "total_seconds": round(sum(seconds.values()), 2),
    }
