-- Connecting to the duckdb_lake catalog from an editor (VS Code with DBCode, the DuckDB CLI, ...): run the
-- statements one at a time in a DuckDB connection to the local file next to this one, reader.duckdb (git
-- ignores it; any new DuckDB file works the same).
-- The catalog is a DuckDB file of views over parquet in S3 (dbt/macros/duckdb_lake.sql, data-platforms/README.md).
-- The sources' lake is the same kind of file: s3://data-lab-curated/catalog/lake.duckdb (dagster/README.md).

-- 1. The DuckDB the editor runs. The catalog is written by the repo's DuckDB (2.0.1): an older one can't
--    open it, so this must be 2.0 or newer (DBCode ships 2.0.0, which works).
select version();

-- 2. Once per machine: the buckets' keys, from the repo's .env (DATALAB_S3_*). Never commit them here.
--    A persistent secret is saved unencrypted in ~/.duckdb/stored_secrets/ and loaded by every DuckDB
--    from then on; scope keeps it to the curated bucket. The repo's dbt targets don't load stored secrets.
install httpfs;
load httpfs;

-- create persistent secret if not exists datalab_s3 (
--     type s3,
--     key_id '<DATALAB_S3_ACCESS_KEY>',
--     secret '<DATALAB_S3_SECRET_ACCESS_KEY>',
--     region 'us-east-1',
--     endpoint '<DATALAB_S3_ENDPOINT, without https://>',
--     url_style 'path',
--     scope 's3://data-lab-curated/'
-- );

-- 3. Every session: wait out the buckets' throttling (HTTP 503 SlowDown), and attach the catalog read only,
--    as tpch_lake (DBCode's duckdb-lake connection attaches the sources' lake as lake). sf10 for the larger
--    scale. http_retry_wait_ms works from DuckDB 2.0.0; the pipeline's http_retry_throttled_wait_ms only
--    exists from 2.0.1's httpfs, and 2.0.0 refuses it.
set http_retries = 8;
set http_retry_wait_ms = 1000;

attach if not exists 's3://data-lab-curated/data-platforms/duckdb_lake/tpch/sf1/catalog/latest.duckdb'
    as tpch_lake (read_only);

-- 4. What's there, and a query that reads one year's folder only (a filter on the partition column).
select schema_name, view_name from duckdb_views() where database_name = 'tpch_lake' order by view_name;

select ship_mode, count(*) as line_count
from tpch_lake.plat.plat_stg_lineitem
where ship_year = 1995
group by all
order by line_count desc;
