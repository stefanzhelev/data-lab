-- The benchmark's runs on Hugging Face Jobs (every run the same hardware, so the platforms are compared on
-- equal terms; GitHub Actions' runners change CPU from run to run, and laptop runs and the sf0.1 smoke tests
-- were development). Records are runs/<time>_<run id>.json (they start with the year), usage summaries
-- runs/<label>_usage.json. A usage summary without `scope` is the shared host's, not the container's: left out.
CREATE TABLE record AS
SELECT content::JSON AS j
FROM read_text('s3://data-lab-curated/data-platforms/*/tpch/*/runs/2*.json');

CREATE TABLE usage AS
SELECT
    content::JSON ->> '$.label' AS label,
    (content::JSON ->> '$.used.mem_used_gb_peak')::DOUBLE
        - (content::JSON ->> '$.used.mem_used_gb_start')::DOUBLE AS mem_used_gb,
    (content::JSON ->> '$.used.cpu_pct_peak')::DOUBLE AS cpu_pct_peak,
    content::JSON ->> '$.used.scope' AS scope
FROM read_text('s3://data-lab-curated/data-platforms/*/tpch/*/runs/*_usage.json');

-- Every run at sf1 or more, successful or not, with everything the page uses.
CREATE TABLE runs_all AS
SELECT
    j ->> '$.platform' AS platform_key,
    CASE j ->> '$.platform'
        WHEN 'duckdb' THEN 'DuckDB In Memory'
        WHEN 'ducklake' THEN 'DuckLake'
        WHEN 'clickhouse' THEN 'ClickHouse In Memory'
        WHEN 'snowflake' THEN 'Snowflake'
        WHEN 'ducklake_iceberg' THEN 'DuckLake + Iceberg'
        WHEN 'ducklake_local' THEN 'DuckLake, local catalog'
        WHEN 'duckdb_lake' THEN 'DuckDB'
    END AS platform,
    j ->> '$.status' AS status,
    -- DuckDB (duckdb_lake): how its parquet is split, by month (the first runs, which recorded no layout) or year.
    CASE WHEN j ->> '$.platform' = 'duckdb_lake' THEN
        CASE WHEN j ->> '$.layout.partition_by.plat_stg_lineitem' LIKE '%\_year' ESCAPE '\' THEN 'year' ELSE 'month' END
    END AS layout,
    coalesce((j ->> '$.record_version')::INTEGER, 1) AS version,
    (j ->> '$.scale')::DOUBLE AS scale,
    (j ->> '$.started')::TIMESTAMP AS started,
    j ->> '$.machine.cpu_model' AS cpu_model,
    (j ->> '$.machine.cgroup.cpus')::DOUBLE AS cpus,
    (j ->> '$.machine.cgroup.memory_gb')::DOUBLE AS memory_gb,
    j ->> '$.run_id' AS run_id,
    -- Raw to curated: dbt's time, plus publishing as Iceberg for the platform that does, uploading the
    -- catalog file for DuckDB (duckdb_lake), and Snowflake's copies between the buckets and its internal
    -- stages (it cannot use the Hugging Face S3 endpoint).
    (j ->> '$.dbt.elapsed_seconds')::DOUBLE
        + coalesce((j ->> '$.iceberg.seconds')::DOUBLE, 0)
        + coalesce((j ->> '$.catalog.seconds')::DOUBLE, 0)
        + coalesce((j ->> '$.stage.in.seconds')::DOUBLE, 0)
        + coalesce((j ->> '$.stage.out.seconds')::DOUBLE, 0) AS seconds,
    (j ->> '$.dbt.elapsed_seconds')::DOUBLE AS dbt_seconds,
    (j ->> '$.iceberg.seconds')::DOUBLE AS publish_seconds,
    (j ->> '$.catalog.seconds')::DOUBLE AS catalog_seconds,
    (j ->> '$.stage.in.seconds')::DOUBLE AS stage_in_seconds,
    (j ->> '$.stage.in.put_seconds')::DOUBLE AS stage_put_seconds,
    (j ->> '$.stage.out.seconds')::DOUBLE AS stage_out_seconds,
    -- How Snowflake got its raw data: queried in its stage (the first runs) or loaded with COPY INTO.
    CASE WHEN j ->> '$.platform' = 'snowflake' THEN coalesce(j ->> '$.stage.in.load', 'stage_query') END AS load,
    coalesce(j ->> '$.snowflake.size', CASE WHEN j ->> '$.platform' = 'snowflake' THEN 'XSMALL' END) AS warehouse,
    (j ->> '$.snowflake.credits')::DOUBLE AS credits,
    (j ->> '$.dbt.seconds_by_kind.model')::DOUBLE AS model_seconds,
    (j ->> '$.dbt.seconds_by_kind.test')::DOUBLE AS test_seconds,
    (j ->> '$.dbt.seconds_by_kind.operation')::DOUBLE AS export_seconds,
    (j ->> '$.dagster_step_seconds')::DOUBLE AS step_seconds,
    (j ->> '$.footprint.kept_bytes')::DOUBLE AS kept_bytes,
    (j ->> '$.footprint.tables_bytes')::DOUBLE AS tables_bytes,
    (j ->> '$.footprint.raw_tables_bytes')::DOUBLE AS raw_tables_bytes,
    (j ->> '$.footprint.iceberg_metadata_bytes')::DOUBLE AS iceberg_metadata_bytes,
    (j ->> '$.reads.total_seconds')::DOUBLE AS read_seconds,
    j ->> '$.reads.reader' AS reader,
    j -> '$.reads.seconds' AS read_by_query,
    (j ->> '$.rerun.seconds')::DOUBLE AS rerun_seconds,
    j ->> '$.rerun.from' AS rerun_from,
    (j ->> '$.rerun.nodes')::INTEGER AS rerun_nodes,
    (j ->> '$.dbt_max_rss_mb')::DOUBLE AS dbt_rss_mb,
    u.mem_used_gb,
    u.cpu_pct_peak
FROM record
LEFT JOIN usage AS u
    ON u.label = j ->> '$.machine.label'
    AND u.scope IS NOT NULL
WHERE (j ->> '$.scale')::DOUBLE >= 1
  -- sf1 and sf10 only. At sf100 DuckDB and ClickHouse outgrew the container (its memory, then its 50 GB disk),
  -- and the rest were not run: the raw files alone took a third of the buckets' 100 GB quota.
  AND (j ->> '$.scale')::DOUBLE <= 10
  -- sf1 and sf10 only: at sf100, DuckDB and ClickHouse outgrew the container (its 50 GB disk, its memory) and
  -- the benchmark stopped there, before every platform had a run; the page says so instead of showing half a column.
  AND (j ->> '$.scale')::DOUBLE <= 10
  AND j ->> '$.machine.compute' = 'hf-jobs'
  -- Runs with every measurement (record version 2) count from this time: before it, DuckDB gave up on the
  -- Hugging Face buckets' throttling (HTTP 503 SlowDown) after a few retries, so runs failed or had their
  -- times inflated. From it, DuckDB waits throttling out (profiles.yml's settings), with two runs at a time.
  -- The first runs (version 1) are kept for Snowflake's comparison of loads.
  AND (coalesce((j ->> '$.record_version')::INTEGER, 1) = 1 OR (j ->> '$.started')::TIMESTAMP >= TIMESTAMP '2026-12-09 13:13:24');

-- The comparison: the six platforms' successful runs with every measurement (record version 2), Snowflake
-- on its smallest warehouse, loading with COPY INTO. The local-catalog DuckLake and the other warehouse sizes
-- are experiments with their own sections; the first runs (version 1) only in the Snowflake section.
CREATE TABLE runs AS
SELECT * FROM runs_all
WHERE status = 'success'
  AND version >= 2
  AND platform_key IN ('duckdb', 'clickhouse', 'ducklake', 'ducklake_iceberg', 'duckdb_lake', 'snowflake')
  AND (platform_key <> 'snowflake' OR warehouse = 'XSMALL')
  -- DuckDB split by month: the layout the article compares (the year layout is an experiment, runs_all keeps it)
  AND (platform_key <> 'duckdb_lake' OR layout = 'month');

-- Every dbt node of every run, with its step of the pipeline (one row per node and run), the Iceberg
-- publish as one more step, and Snowflake's copies: raw into its tables as a step of their own, curated out
-- of its stage as part of the export.
CREATE TABLE nodes AS
SELECT
    r.j ->> '$.run_id' AS run_id,
    n.key AS node,
    CASE
        WHEN n.key LIKE 'model.%.plat_stg_%' THEN 'Read raw, staging'
        WHEN n.key LIKE 'model.%.plat_int_%' THEN 'Wide table'
        WHEN n.key LIKE 'model.%.plat_mart_%' THEN 'Marts'
        WHEN n.key LIKE 'test.%' THEN 'Tests'
        WHEN n.key LIKE 'operation.%on-run-end%' THEN 'Export to curated'
        ELSE 'Other'
    END AS step,
    (n.value ->> '$.seconds')::DOUBLE AS seconds
FROM record AS r, json_each(r.j -> '$.dbt.nodes') AS n
WHERE r.j ->> '$.run_id' IN (SELECT run_id FROM runs_all WHERE status = 'success')
UNION ALL
SELECT run_id, 'iceberg', 'Publish as Iceberg', publish_seconds FROM runs_all WHERE publish_seconds IS NOT NULL
UNION ALL
SELECT run_id, 'catalog', 'Publish catalog file', catalog_seconds FROM runs_all WHERE catalog_seconds IS NOT NULL
UNION ALL
SELECT run_id, 'stage_in', 'Load raw into Snowflake', stage_in_seconds FROM runs_all WHERE stage_in_seconds IS NOT NULL
UNION ALL
SELECT run_id, 'stage_out', 'Export to curated', stage_out_seconds FROM runs_all WHERE stage_out_seconds IS NOT NULL;

-- The Iceberg publish, table by table: its rows and seconds, per run.
CREATE TABLE iceberg_tables AS
SELECT r.j ->> '$.run_id' AS run_id, t.key AS table_name,
    (t.value ->> '$.rows')::BIGINT AS rows, (t.value ->> '$.seconds')::DOUBLE AS seconds
FROM record AS r, json_each(r.j -> '$.iceberg.tables') AS t
WHERE r.j ->> '$.run_id' IN (SELECT run_id FROM runs);

-- Prices, for the cost section (list prices, December 2026): a Hugging Face Jobs cpu-upgrade container
-- ($0.03 an hour, `hf jobs hardware`), Snowflake Standard edition in AWS us-east-1 ($2 a credit, $23 a TB
-- a month stored), Hugging Face private storage ($18 a TB a month, huggingface.co/storage).
CREATE TABLE prices AS
SELECT 0.03 AS hf_job_per_hour, 2.00 AS snowflake_per_credit, 23.0 AS snowflake_per_tb_month, 18.0 AS hf_per_tb_month;

-- The read queries, one row per query: from each run of the comparison whose own reads worked, and from
-- data-platforms/reads.py where they did not (the DuckLake platforms at sf10, which the buckets throttled:
-- measured again on their own, the same hardware, four threads). `threads` is DuckDB's (null for Snowflake).
CREATE TABLE reads AS
SELECT r.platform, r.platform_key, r.scale, r.run_id AS source,
    q.key AS query, (q.value)::DOUBLE AS seconds,
    (j ->> '$.reads.threads')::INTEGER AS threads
FROM runs AS r
JOIN record ON record.j ->> '$.run_id' = r.run_id,
    json_each(r.read_by_query) AS q
WHERE r.read_by_query IS NOT NULL
UNION ALL
SELECT names.platform, p.platform_key, p.scale, 'reads.py', q.key, (q.value)::DOUBLE, p.threads
FROM (SELECT DISTINCT platform_key, platform FROM runs) AS names
JOIN (
    SELECT content::JSON ->> '$.platform' AS platform_key, (content::JSON ->> '$.scale')::DOUBLE AS scale,
        content::JSON -> '$.reads.seconds' AS by_query, (content::JSON ->> '$.reads.threads')::INTEGER AS threads
    FROM read_text('s3://data-lab-curated/data-platforms/*/tpch/*/reads/*.json')
) AS p USING (platform_key),
    json_each(p.by_query) AS q;
