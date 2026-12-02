-- Section 3: the 20 countries with the highest usage per working-age person in the latest period
-- (Anthropic Usage Index: share of usage / share of the 15-64 population; 1 = proportional).
SELECT country_name AS country, usage_per_capita_index
FROM country_usage
WHERE date_start = (SELECT max(date_start) FROM country_usage) AND usage_per_capita_index IS NOT NULL
ORDER BY usage_per_capita_index DESC, country
LIMIT 20
