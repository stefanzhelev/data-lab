-- One row: the numbers the page quotes, at sf1 (medians over the runs; step times are medians of their
-- per-run sums, as in steps.sql), and the machine every run had.
WITH m AS (
    SELECT
        platform_key,
        median(seconds) AS total,
        median(model_seconds) AS models,
        median(test_seconds) AS tests,
        median(publish_seconds) AS publish,
        median(catalog_seconds) AS catalog,
        median(mem_used_gb) AS mem,
        median(cpu_pct_peak) AS cpu
    FROM runs WHERE scale = 1 GROUP BY ALL
),
v AS (
    SELECT
        max(total) FILTER (platform_key = 'duckdb') AS duckdb,
        max(total) FILTER (platform_key = 'ducklake') AS ducklake,
        max(total) FILTER (platform_key = 'ducklake_iceberg') AS iceberg,
        max(total) FILTER (platform_key = 'clickhouse') AS clickhouse,
        max(total) FILTER (platform_key = 'snowflake') AS snowflake,
        max(total) FILTER (platform_key = 'duckdb_lake') AS duckdb_lake
    FROM m
),
staging AS (
    SELECT r.platform_key, median(s) AS s FROM (
        SELECT run_id, sum(seconds) AS s FROM nodes WHERE step = 'Read raw, staging' GROUP BY ALL
    ) JOIN runs AS r USING (run_id) WHERE r.scale = 1 GROUP BY ALL
)
SELECT
    (SELECT count(*) FROM runs WHERE scale = 1) AS runs,
    (SELECT count(DISTINCT platform_key) FROM runs WHERE scale = 1) AS platforms,
    round(v.duckdb, 1) AS duckdb,
    round(v.clickhouse, 1) AS clickhouse,
    round(v.ducklake, 1) AS ducklake,
    round(v.iceberg, 1) AS iceberg,
    round(v.snowflake, 1) AS snowflake,
    round(v.duckdb_lake, 1) AS duckdb_lake,
    round(v.duckdb_lake / v.duckdb, 1) AS duckdb_lake_vs_duckdb,
    (SELECT round(catalog, 2) FROM m WHERE platform_key = 'duckdb_lake') AS duckdb_lake_catalog,
    (SELECT round(models, 1) FROM m WHERE platform_key = 'duckdb_lake') AS duckdb_lake_models,
    (SELECT round(tests, 1) FROM m WHERE platform_key = 'duckdb_lake') AS duckdb_lake_tests,
    (SELECT round(s, 1) FROM staging WHERE platform_key = 'duckdb_lake') AS duckdb_lake_staging,
    round(v.ducklake / v.duckdb, 1) AS ducklake_vs_duckdb,
    round(v.clickhouse / v.duckdb, 1) AS clickhouse_vs_duckdb,
    round(v.ducklake - v.duckdb, 1) AS ducklake_adds,
    round(v.iceberg - v.ducklake, 1) AS iceberg_adds,
    (SELECT round(publish, 1) FROM m WHERE platform_key = 'ducklake_iceberg') AS iceberg_publish,
    (SELECT round(median(stage_in_seconds), 1) FROM runs WHERE scale = 1) AS snowflake_in,
    (SELECT round(median(stage_out_seconds), 1) FROM runs WHERE scale = 1) AS snowflake_out,
    (SELECT round(median(dbt_seconds), 1) FROM runs WHERE scale = 1 AND platform_key = 'snowflake') AS snowflake_dbt,
    (SELECT round(snowflake / duckdb, 1) FROM v) AS snowflake_vs_duckdb,
    (SELECT count(DISTINCT table_name) FROM iceberg_tables) AS iceberg_tables,
    (SELECT round(avg(seconds), 1) FROM iceberg_tables WHERE table_name = 'plat_stg_lineitem') AS iceberg_lineitem_s,
    (SELECT round(avg(seconds), 1) FROM iceberg_tables WHERE table_name = 'plat_stg_region') AS iceberg_region_s,
    (SELECT max(rows) FROM iceberg_tables WHERE table_name = 'plat_stg_lineitem') AS iceberg_lineitem_rows,
    (SELECT round(tests, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake_tests,
    (SELECT round(tests, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb_tests,
    (SELECT round(models, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake_models,
    (SELECT round(models, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb_models,
    (SELECT round(s, 1) FROM staging WHERE platform_key = 'duckdb') AS duckdb_staging,
    (SELECT round(s, 1) FROM staging WHERE platform_key = 'ducklake') AS ducklake_staging,
    (SELECT round(s, 1) FROM staging WHERE platform_key = 'clickhouse') AS clickhouse_staging,
    (SELECT round(mem, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb_mem,
    (SELECT round(mem, 1) FROM m WHERE platform_key = 'clickhouse') AS clickhouse_mem,
    (SELECT round(mem, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake_mem,
    (SELECT round(cpu, 0) FROM m WHERE platform_key = 'duckdb') AS duckdb_cpu,
    (SELECT round(cpu, 0) FROM m WHERE platform_key = 'clickhouse') AS clickhouse_cpu,
    (SELECT max(cpus)::INTEGER FROM runs) AS cpus,
    (SELECT round(max(memory_gb), 0)::INTEGER FROM runs) AS memory_gb,
    (SELECT string_agg(DISTINCT cpu_model, ', ') FROM runs) AS cpu_model,
    (SELECT max(started)::DATE FROM runs)::VARCHAR AS last_run
FROM v;
