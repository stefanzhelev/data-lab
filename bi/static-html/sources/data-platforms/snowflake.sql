-- Table: Snowflake's variants. How it got the raw data (queried where it was staged, the first runs, or loaded
-- with COPY INTO) and its warehouse's size, at each scale: raw to curated, and the credits a run used. The
-- comparison elsewhere is COPY INTO on the smallest warehouse (XSMALL, 1 credit an hour).
SELECT
    CASE load WHEN 'copy_into' THEN 'COPY INTO tables' ELSE 'Query the stage' END AS load_method,
    warehouse,
    scale,
    count(*) AS runs,
    round(median(seconds), 1) AS seconds,
    round(median(stage_in_seconds), 1) AS load_seconds,
    round(median(stage_put_seconds), 1) AS put_seconds,
    round(median(stage_in_seconds - stage_put_seconds), 1) AS copy_seconds,
    round(median(dbt_seconds), 1) AS dbt_seconds,
    round(median(credits), 4) AS credits,
    -- The first runs' credits were not measured: no cost for them rather than the container's alone
    round(median(seconds) / 3600 * any_value(p.hf_job_per_hour) + median(credits) * any_value(p.snowflake_per_credit), 4) AS usd_per_run
FROM runs_all, prices AS p
WHERE platform_key = 'snowflake' AND status = 'success'
GROUP BY load_method, warehouse, scale
ORDER BY scale, load_method, CASE warehouse WHEN 'XSMALL' THEN 1 WHEN 'SMALL' THEN 2 WHEN 'MEDIUM' THEN 3 ELSE 4 END;
