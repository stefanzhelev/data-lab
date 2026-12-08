-- The benchmark's runs: one row per successful run on Hugging Face Jobs at sf1 or more, with what it used
-- of its container. Only Hugging Face Jobs: every run gets the same hardware, so the platforms are compared
-- on equal terms (GitHub Actions' runners change CPU from run to run; laptop runs and the sf0.1 smoke tests
-- were development). A usage summary without `scope` comes from before machine.py measured a container's
-- own use (it is the shared host's), so it is left out.
-- Records are runs/<time>_<run id>.json (they start with the year), usage summaries runs/<label>_usage.json.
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

CREATE TABLE runs AS
SELECT
    j ->> '$.platform' AS platform_key,
    CASE j ->> '$.platform'
        WHEN 'duckdb' THEN 'DuckDB in memory'
        WHEN 'ducklake' THEN 'DuckLake'
        WHEN 'clickhouse' THEN 'ClickHouse'
        WHEN 'snowflake' THEN 'Snowflake'
        WHEN 'ducklake_iceberg' THEN 'DuckLake + Iceberg'
    END AS platform,
    (j ->> '$.scale')::DOUBLE AS scale,
    (j ->> '$.started')::TIMESTAMP AS started,
    j ->> '$.machine.cpu_model' AS cpu_model,
    (j ->> '$.machine.cgroup.cpus')::DOUBLE AS cpus,
    (j ->> '$.machine.cgroup.memory_gb')::DOUBLE AS memory_gb,
    j ->> '$.run_id' AS run_id,
    -- Raw to curated: dbt's time, plus publishing as Iceberg for the platform that does, and Snowflake's
    -- copies between the buckets and its internal stages (it cannot use the Hugging Face S3 endpoint).
    (j ->> '$.dbt.elapsed_seconds')::DOUBLE
        + coalesce((j ->> '$.iceberg.seconds')::DOUBLE, 0)
        + coalesce((j ->> '$.stage.in.seconds')::DOUBLE, 0)
        + coalesce((j ->> '$.stage.out.seconds')::DOUBLE, 0) AS seconds,
    (j ->> '$.dbt.elapsed_seconds')::DOUBLE AS dbt_seconds,
    (j ->> '$.iceberg.seconds')::DOUBLE AS publish_seconds,
    (j ->> '$.stage.in.seconds')::DOUBLE AS stage_in_seconds,
    (j ->> '$.stage.out.seconds')::DOUBLE AS stage_out_seconds,
    (j ->> '$.dbt.seconds_by_kind.model')::DOUBLE AS model_seconds,
    (j ->> '$.dbt.seconds_by_kind.test')::DOUBLE AS test_seconds,
    (j ->> '$.dbt.seconds_by_kind.operation')::DOUBLE AS export_seconds,
    (j ->> '$.dagster_step_seconds')::DOUBLE AS step_seconds,
    u.mem_used_gb,
    u.cpu_pct_peak
FROM record
LEFT JOIN usage AS u
    ON u.label = j ->> '$.machine.label'
    AND u.scope IS NOT NULL
WHERE j ->> '$.status' = 'success'
  AND (j ->> '$.scale')::DOUBLE >= 1
  AND j ->> '$.machine.compute' = 'hf-jobs'
  -- The first DuckLake + Iceberg runs published one table at a time, where dbt builds four at a time:
  -- only runs that publish on the same terms as dbt (iceberg.threads in the record) count.
  AND (j ->> '$.platform' <> 'ducklake_iceberg' OR j ->> '$.iceberg.threads' IS NOT NULL);

-- Every dbt node of every run above, with its step of the pipeline (one row per node and run), the Iceberg
-- publish as one more step, and Snowflake's copies: raw into its stage as a step of their own, curated out
-- of it as part of the export.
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
WHERE r.j ->> '$.run_id' IN (SELECT run_id FROM runs)
UNION ALL
SELECT run_id, 'iceberg', 'Publish as Iceberg', publish_seconds FROM runs WHERE publish_seconds IS NOT NULL
UNION ALL
SELECT run_id, 'stage_in', 'Copy raw into Snowflake', stage_in_seconds FROM runs WHERE stage_in_seconds IS NOT NULL
UNION ALL
SELECT run_id, 'stage_out', 'Export to curated', stage_out_seconds FROM runs WHERE stage_out_seconds IS NOT NULL;

-- The Iceberg publish, table by table: its rows and seconds, per run.
CREATE TABLE iceberg_tables AS
SELECT r.j ->> '$.run_id' AS run_id, t.key AS table_name,
    (t.value ->> '$.rows')::BIGINT AS rows, (t.value ->> '$.seconds')::DOUBLE AS seconds
FROM record AS r, json_each(r.j -> '$.iceberg.tables') AS t
WHERE r.j ->> '$.run_id' IN (SELECT run_id FROM runs);
