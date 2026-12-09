-- Table: DuckLake with its catalog in Neon (Postgres in AWS us-east-2, the buckets' region away) against the
-- same DuckLake with its catalog in a DuckDB file next to the compute: raw to curated, re-run and reads.
SELECT
    platform,
    scale,
    count(*) AS runs,
    round(median(seconds), 1) AS seconds,
    round(median(rerun_seconds), 1) AS rerun_seconds,
    round(median(read_seconds), 1) AS read_seconds
FROM runs_all
WHERE platform_key IN ('ducklake', 'ducklake_local') AND status = 'success' AND version >= 2
GROUP BY ALL
ORDER BY scale, platform;
