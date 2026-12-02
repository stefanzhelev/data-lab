-- split: source
-- Section 1: what conversations are for, % per period (stacked to 100). The first weekly release
-- (Aug 2025) has no use cases.
SELECT source_name(g.source_id) AS source, p.period,
       round(max(value) FILTER (WHERE metric_id = 'use_case_work_pct'), 1)       AS "Work",
       round(max(value) FILTER (WHERE metric_id = 'use_case_personal_pct'), 1)   AS "Personal",
       round(max(value) FILTER (WHERE metric_id = 'use_case_coursework_pct'), 1) AS "Coursework"
FROM global_trends AS g JOIN periods AS p USING (date_start)
WHERE g.metric_group = 'use_case'
GROUP BY ALL
ORDER BY source, min(p.date_start)
