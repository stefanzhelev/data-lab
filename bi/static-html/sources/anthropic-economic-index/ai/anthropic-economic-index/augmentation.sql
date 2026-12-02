-- Section 2: augmentation's share of collaboration (task iteration, learning, validation, over all
-- patterns but "none"), %, per period; one column per source.
SELECT period, "Claude.ai", "1P API" FROM (
    PIVOT (
        SELECT p.date_start, p.period, source_name(g.source_id) AS source, round(g.value, 1) AS value
        FROM global_trends AS g JOIN periods AS p USING (date_start)
        WHERE g.metric_id = 'collaboration_bucket_augmentation_pct'
    ) ON source IN ('Claude.ai', '1P API') USING first(value)
)
ORDER BY date_start
