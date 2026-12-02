-- Section 3: the 20 countries with the largest share of Claude.ai usage in the latest period, %.
SELECT country_name AS country, round(usage_pct, 1) AS usage_pct
FROM country_usage
WHERE date_start = (SELECT max(date_start) FROM country_usage)
ORDER BY usage_pct DESC, country
LIMIT 20
