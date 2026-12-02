-- Section 7: the average conversation per source and period: the means and yes-shares that every
-- release since Nov 2025 has, to show where the monthly release's method changes them.
SELECT source_name(g.source_id) AS source, p.period,
       round(max(value) FILTER (WHERE metric_id = 'ai_autonomy_mean'), 2)           AS ai_autonomy,
       round(max(value) FILTER (WHERE metric_id = 'human_education_years_mean'), 1) AS human_education_years,
       round(max(value) FILTER (WHERE metric_id = 'human_only_time_mean'), 1)       AS human_only_time,
       round(max(value) FILTER (WHERE metric_id = 'human_with_ai_time_mean'), 1)    AS human_with_ai_time,
       round(max(value) FILTER (WHERE metric_id = 'multitasking_pct'), 1)           AS multitasking_pct,
       round(max(value) FILTER (WHERE metric_id = 'task_success_pct'), 1)           AS task_success_pct
FROM global_trends AS g JOIN periods AS p USING (date_start)
WHERE g.metric_group IN ('mean', 'share')
GROUP BY ALL
HAVING ai_autonomy IS NOT NULL
ORDER BY source DESC, min(p.date_start)
