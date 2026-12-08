-- Table: every platform, place and scale; medians over the runs. Model and test seconds are summed over
-- dbt's nodes, which run 4 at a time, so they can add up to more than the dbt time.
SELECT
    platform,
    compute,
    scale,
    count(*) AS runs,
    round(median(dbt_seconds), 1) AS dbt_seconds,
    round(min(dbt_seconds), 1) AS dbt_min,
    round(max(dbt_seconds), 1) AS dbt_max,
    round(median(model_seconds), 1) AS model_seconds,
    round(median(test_seconds), 1) AS test_seconds,
    round(median(export_seconds), 1) AS export_seconds,
    round(median(step_seconds), 0) AS step_seconds,
    round(median(mem_used_gb), 1) AS mem_used_gb,
    round(median(cpu_pct_peak), 0) AS cpu_pct_peak,
    max(cpus)::INTEGER AS cpus
FROM runs
GROUP BY platform, compute, scale
ORDER BY scale DESC, platform, compute;
