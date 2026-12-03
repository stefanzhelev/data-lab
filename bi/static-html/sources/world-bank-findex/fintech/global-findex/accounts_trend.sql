-- Section 1: adults with an account (a bank or similar institution, or mobile money), in percent, by
-- survey round: the world, the developing regions and the high-income economies.
SELECT wave::varchar AS round,
       round(max(100 * value) FILTER (WHERE economy = 'WLD'), 1) AS "World",
       round(max(100 * value) FILTER (WHERE economy = 'HIC'), 1) AS "High income",
       round(max(100 * value) FILTER (WHERE economy = 'EAP'), 1) AS "East Asia & Pacific",
       round(max(100 * value) FILTER (WHERE economy = 'ECA'), 1) AS "Europe & Central Asia",
       round(max(100 * value) FILTER (WHERE economy = 'LAC'), 1) AS "Latin America & Caribbean",
       round(max(100 * value) FILTER (WHERE economy = 'MNA'), 1) AS "Middle East & North Africa",
       round(max(100 * value) FILTER (WHERE economy = 'SAS'), 1) AS "South Asia",
       round(max(100 * value) FILTER (WHERE economy = 'SSA'), 1) AS "Sub-Saharan Africa"
FROM indicators
WHERE indicator = 'account_t_d'
GROUP BY wave
ORDER BY wave
