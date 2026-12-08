-- One row: the numbers the findings quote, at sf1 (medians).
WITH m AS (
    SELECT platform_key, compute, median(dbt_seconds) AS dbt, median(test_seconds) AS tests
    FROM runs WHERE scale = 1 GROUP BY ALL
),
g AS (SELECT * FROM m WHERE compute = 'GitHub Actions'),
h AS (SELECT * FROM m WHERE compute = 'Hugging Face Jobs')
SELECT
    (SELECT count(*) FROM runs WHERE scale = 1) AS runs,
    (SELECT round(dbt, 1) FROM g WHERE platform_key = 'duckdb') AS duckdb_gha,
    (SELECT round(dbt, 1) FROM h WHERE platform_key = 'duckdb') AS duckdb_hf,
    (SELECT round(dbt, 1) FROM g WHERE platform_key = 'clickhouse') AS clickhouse_gha,
    (SELECT round(dbt, 1) FROM h WHERE platform_key = 'clickhouse') AS clickhouse_hf,
    (SELECT round(dbt, 1) FROM g WHERE platform_key = 'ducklake') AS ducklake_gha,
    (SELECT round(dbt, 1) FROM h WHERE platform_key = 'ducklake') AS ducklake_hf,
    (SELECT round(tests, 0) FROM g WHERE platform_key = 'ducklake') AS ducklake_tests_gha,
    (SELECT round(tests, 0) FROM h WHERE platform_key = 'ducklake') AS ducklake_tests_hf,
    (SELECT round(tests, 1) FROM g WHERE platform_key = 'duckdb') AS duckdb_tests_gha,
    round((SELECT dbt FROM g WHERE platform_key = 'ducklake') / (SELECT dbt FROM g WHERE platform_key = 'duckdb'), 0)
        AS ducklake_vs_duckdb_gha,
    round((SELECT dbt FROM g WHERE platform_key = 'ducklake') / (SELECT dbt FROM h WHERE platform_key = 'ducklake'), 1)
        AS ducklake_gha_vs_hf,
    (SELECT round(min(step_seconds - dbt_seconds), 0) FROM runs WHERE scale = 1) AS overhead_min,
    (SELECT round(max(step_seconds - dbt_seconds), 0) FROM runs WHERE scale = 1) AS overhead_max,
    (SELECT count(DISTINCT cpu_model) FROM runs WHERE compute = 'GitHub Actions') AS gha_cpu_models,
    (SELECT count(*) FROM runs WHERE compute = 'GitHub Actions') AS gha_runs,
    (SELECT count(DISTINCT cpu_model) FROM runs WHERE compute = 'Hugging Face Jobs') AS hf_cpu_models,
    (SELECT max(started)::DATE FROM runs)::VARCHAR AS last_run;
