-- Section 2: adults with a mobile money account, in percent, by round from 2014 (when the survey first
-- asks), in the regions where it spread most, the developing economies and the world.
SELECT wave::varchar AS round,
       round(max(100 * value) FILTER (WHERE economy = 'SSA'), 1) AS "Sub-Saharan Africa",
       round(max(100 * value) FILTER (WHERE economy = 'LAC'), 1) AS "Latin America & Caribbean",
       round(max(100 * value) FILTER (WHERE economy = 'SAS'), 1) AS "South Asia",
       round(max(100 * value) FILTER (WHERE economy = 'LMY'), 1) AS "Developing economies",
       round(max(100 * value) FILTER (WHERE economy = 'WLD'), 1) AS "World"
FROM indicators
WHERE indicator = 'mobileaccount_t_d'
GROUP BY wave
ORDER BY wave
