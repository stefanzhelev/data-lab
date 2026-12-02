-- Section 8: every country published in the latest period.
SELECT country_name AS country, usage_rank, round(usage_pct, 2) AS usage_pct, usage_per_capita_index,
       round(use_case_work_pct, 1) AS work_pct, round(automation_pct, 1) AS automation_pct,
       round(ai_autonomy_mean, 2) AS ai_autonomy
FROM country_usage
WHERE date_start = (SELECT max(date_start) FROM country_usage)
ORDER BY usage_rank, country
