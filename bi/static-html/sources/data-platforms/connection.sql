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
    END AS platform,
    (j ->> '$.scale')::DOUBLE AS scale,
    (j ->> '$.started')::TIMESTAMP AS started,
    j ->> '$.machine.cpu_model' AS cpu_model,
    (j ->> '$.machine.cgroup.cpus')::DOUBLE AS cpus,
    (j ->> '$.machine.cgroup.memory_gb')::DOUBLE AS memory_gb,
    (j ->> '$.dbt.elapsed_seconds')::DOUBLE AS dbt_seconds,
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
  AND j ->> '$.machine.compute' = 'hf-jobs';
