-- The headline numbers, one row: Claude.ai in the latest month, and the change from the month before
-- (shares as fractions, for the pct formats).
WITH g AS (
    SELECT * FROM global_trends WHERE source_id = 'claude_ai' AND cadence = 'month'
),
latest AS (SELECT max(date_start) AS d FROM g),
prev AS (SELECT max(date_start) AS d FROM g WHERE date_start < (SELECT d FROM latest)),
v AS (
    SELECT metric_id,
           max(value) FILTER (WHERE date_start = (SELECT d FROM latest)) AS now,
           max(value) FILTER (WHERE date_start = (SELECT d FROM prev)) AS before
    FROM g GROUP BY metric_id
)
SELECT
    (SELECT period_label FROM periods WHERE date_start = (SELECT d FROM latest)) AS period,
    (SELECT period_label FROM periods WHERE date_start = (SELECT d FROM prev)) AS previous,
    round(max(now) FILTER (WHERE metric_id = 'use_case_work_pct') / 100, 4) AS work_share,
    round(max(now - before) FILTER (WHERE metric_id = 'use_case_work_pct') / 100, 4) AS work_change,
    round(max(now) FILTER (WHERE metric_id = 'collaboration_bucket_augmentation_pct') / 100, 4) AS augmentation_share,
    round(max(now - before) FILTER (WHERE metric_id = 'collaboration_bucket_augmentation_pct') / 100, 4) AS augmentation_change,
    (SELECT round(usage_pct / 100, 4) FROM country_usage
     WHERE iso_alpha_3 = 'USA' AND date_start = (SELECT d FROM latest)) AS us_share,
    (SELECT count(*) FROM country_usage WHERE date_start = (SELECT d FROM latest)) AS countries
FROM v
