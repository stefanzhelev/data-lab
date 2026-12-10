-- Table: raw to curated at each scale, per platform (median over its runs), and its ratio to sf1. Scale 1 is
-- TPC-H's ~1 GB of data in memory (~0.2 GB of parquet), 10 ten times it.
WITH ok AS (
    SELECT platform, scale, count(*) AS runs, median(seconds) AS seconds_median
    FROM runs GROUP BY ALL
),
failed AS (
    SELECT platform, scale, count(*) AS failed_runs
    FROM runs_all
    -- None count: at sf1 and sf10 every failure was the buckets' throttling or the benchmark's own bug, and re-run
    WHERE status <> 'success' AND version >= 2 AND scale > 10
      AND platform_key IN ('duckdb', 'clickhouse', 'ducklake', 'ducklake_iceberg', 'duckdb_lake', 'snowflake')
      AND (platform_key <> 'snowflake' OR warehouse = 'XSMALL')
    GROUP BY ALL
),
one AS (SELECT platform, seconds_median AS sf1_seconds FROM ok WHERE scale = 1)
SELECT
    coalesce(ok.platform, f.platform) AS platform,
    coalesce(ok.scale, f.scale) AS scale,
    coalesce(ok.runs, 0) AS runs,
    coalesce(f.failed_runs, 0) AS failed_runs,
    round(ok.seconds_median, 1) AS seconds,
    round(ok.seconds_median / one.sf1_seconds, 1) AS times_sf1
FROM ok
FULL JOIN failed AS f USING (platform, scale)
LEFT JOIN one ON one.platform = coalesce(ok.platform, f.platform)
ORDER BY scale, seconds NULLS LAST;
