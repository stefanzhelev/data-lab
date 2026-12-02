-- Section 5: the 15 US states with the highest usage per working-age person in the latest period
-- (the per-capita index is published for US states in the monthly release only).
SELECT replace(subregion_id, 'US-', '') AS state, usage_per_capita_index, round(usage_pct, 1) AS usage_pct
FROM subregion_usage
WHERE iso_alpha_2 = 'US'
  AND date_start = (SELECT max(date_start) FROM subregion_usage)
  AND usage_per_capita_index IS NOT NULL
ORDER BY usage_per_capita_index DESC, state
LIMIT 15
