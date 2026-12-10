-- Table: every platform and scale; medians over the runs. Model and test seconds are summed over dbt's
-- nodes, which run 4 at a time, so they can add up to more than the dbt time.
SELECT
    platform,
    scale,
    count(*) AS runs,
    round(median(seconds), 1) AS seconds,
    round(min(seconds), 1) AS seconds_min,
    round(max(seconds), 1) AS seconds_max,
    round(median(dbt_seconds), 1) AS dbt_seconds,
    round(median(publish_seconds), 1) AS publish_seconds,
    round(median(catalog_seconds), 2) AS catalog_seconds,
    nullif(round(median(coalesce(stage_in_seconds, 0) + coalesce(stage_out_seconds, 0)), 1), 0) AS stage_seconds,
    round(median(model_seconds), 1) AS model_seconds,
    round(median(test_seconds), 1) AS test_seconds,
    round(median(export_seconds), 1) AS export_seconds,
    round(median(mem_used_gb), 1) AS mem_used_gb,
    round(median(cpu_pct_peak), 0) AS cpu_pct_peak
FROM runs
GROUP BY platform, scale
ORDER BY scale DESC, seconds;
