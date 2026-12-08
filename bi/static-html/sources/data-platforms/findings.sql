-- One row: the numbers the page quotes, at sf1 (medians), and the machine every run had.
WITH m AS (
    SELECT
        platform_key,
        median(dbt_seconds) AS dbt,
        median(model_seconds) AS models,
        median(test_seconds) AS tests,
        median(mem_used_gb) AS mem,
        median(cpu_pct_peak) AS cpu
    FROM runs WHERE scale = 1 GROUP BY ALL
)
SELECT
    (SELECT count(*) FROM runs WHERE scale = 1) AS runs,
    (SELECT round(dbt, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb,
    (SELECT round(dbt, 1) FROM m WHERE platform_key = 'clickhouse') AS clickhouse,
    (SELECT round(dbt, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake,
    round((SELECT dbt FROM m WHERE platform_key = 'ducklake') / (SELECT dbt FROM m WHERE platform_key = 'duckdb'), 1)
        AS ducklake_vs_duckdb,
    round((SELECT dbt FROM m WHERE platform_key = 'clickhouse') / (SELECT dbt FROM m WHERE platform_key = 'duckdb'), 1)
        AS clickhouse_vs_duckdb,
    (SELECT round(tests, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake_tests,
    (SELECT round(tests, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb_tests,
    (SELECT round(models, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake_models,
    (SELECT round(models, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb_models,
    (SELECT round(mem, 1) FROM m WHERE platform_key = 'duckdb') AS duckdb_mem,
    (SELECT round(mem, 1) FROM m WHERE platform_key = 'clickhouse') AS clickhouse_mem,
    (SELECT round(mem, 1) FROM m WHERE platform_key = 'ducklake') AS ducklake_mem,
    (SELECT round(cpu, 0) FROM m WHERE platform_key = 'duckdb') AS duckdb_cpu,
    (SELECT round(cpu, 0) FROM m WHERE platform_key = 'clickhouse') AS clickhouse_cpu,
    (SELECT round(cpu, 0) FROM m WHERE platform_key = 'ducklake') AS ducklake_cpu,
    (SELECT max(cpus)::INTEGER FROM runs) AS cpus,
    (SELECT round(max(memory_gb), 0)::INTEGER FROM runs) AS memory_gb,
    (SELECT string_agg(DISTINCT cpu_model, ', ') FROM runs) AS cpu_model,
    (SELECT max(started)::DATE FROM runs)::VARCHAR AS last_run;
