-- Chart: where the time goes, at sf1: per platform, the seconds each step of the pipeline took, summed over
-- its models or tests, the median over the runs (as every time on the page: one run the buckets throttled
-- does not move it). dbt runs four nodes at a time, so a platform's steps add
-- up to more than its raw-to-curated time. Fastest platform first; one column per step, in pipeline order.
WITH per_run AS (
    SELECT r.platform, n.run_id, n.step, sum(n.seconds) AS seconds
    FROM nodes AS n JOIN runs AS r USING (run_id)
    WHERE r.scale = 1
    GROUP BY ALL
),
avg_step AS (
    SELECT platform, step, median(seconds) AS seconds FROM per_run GROUP BY ALL
),
total AS (
    SELECT platform, median(seconds) AS total FROM runs WHERE scale = 1 GROUP BY ALL
)
SELECT
    a.platform,
    round(coalesce(sum(seconds) FILTER (step = 'Load raw into Snowflake'), 0), 1) AS "Load raw into Snowflake",
    round(sum(seconds) FILTER (step = 'Read raw, staging'), 1) AS "Read raw, staging",
    round(sum(seconds) FILTER (step = 'Wide table'), 1) AS "Wide table",
    round(sum(seconds) FILTER (step = 'Marts'), 1) AS "Marts",
    round(sum(seconds) FILTER (step = 'Tests'), 1) AS "Tests",
    round(sum(seconds) FILTER (step = 'Export to curated'), 1) AS "Export to curated",
    round(coalesce(sum(seconds) FILTER (step = 'Publish as Iceberg'), 0), 1) AS "Publish as Iceberg",
    round(coalesce(sum(seconds) FILTER (step = 'Publish catalog file'), 0), 1) AS "Publish catalog file"
FROM avg_step AS a JOIN total AS t USING (platform)
GROUP BY a.platform, t.total
ORDER BY t.total;
