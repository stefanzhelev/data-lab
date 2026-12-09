-- Table: per platform and scale, what it keeps (footprint), how fast its kept tables read, how long one
-- changed mart takes to be curated again, and what a run and a month of daily runs cost (medians over runs).
--   footprint  bytes of the tables the platform keeps after a run (Iceberg's metadata files included;
--              Snowflake's raw tables too, which it loads to work from). Old snapshots come on top.
--   reads      TPC-H Q1, Q3, Q5 and Q6 on the kept staging tables, each on its first run
--   re-run     one mart changed: rebuilt from the kept tables where there are any, from raw where not
--   cost       the container's time ($0.03 an hour) while raw becomes curated, plus Snowflake's credits
--              ($2 each), and a month: 30 daily runs and the kept bytes stored for the month
SELECT
    r.platform,
    r.scale,
    round(median(r.kept_bytes) / 1e9, 3) AS kept_gb,
    any_value(rd.read_seconds) AS read_seconds,
    round(median(r.rerun_seconds), 1) AS rerun_seconds,
    any_value(r.rerun_from) AS rerun_from,
    round(median(r.rerun_seconds) / median(r.seconds), 2) AS rerun_share,
    round(median(r.credits), 4) AS credits,
    round(median(r.seconds) / 3600 * any_value(p.hf_job_per_hour) + coalesce(median(r.credits), 0) * any_value(p.snowflake_per_credit), 4) AS usd_per_run,
    round(30 * (median(r.seconds) / 3600 * any_value(p.hf_job_per_hour) + coalesce(median(r.credits), 0) * any_value(p.snowflake_per_credit))
        + median(r.kept_bytes) / 1e12 * any_value(CASE WHEN r.platform_key = 'snowflake' THEN p.snowflake_per_tb_month ELSE p.hf_per_tb_month END), 2) AS usd_per_month
FROM runs AS r
CROSS JOIN prices AS p
-- The four queries' total: the median of each query, summed
LEFT JOIN (
    SELECT platform, scale, round(sum(query_seconds), 1) AS read_seconds
    FROM (SELECT platform, scale, query, median(seconds) AS query_seconds FROM reads GROUP BY ALL)
    GROUP BY ALL
) AS rd ON rd.platform = r.platform AND rd.scale = r.scale
GROUP BY r.platform, r.scale
ORDER BY r.scale, usd_per_run;
