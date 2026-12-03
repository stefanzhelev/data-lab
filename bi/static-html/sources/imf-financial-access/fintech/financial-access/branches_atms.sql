-- Section 1: the median country's commercial bank branches and ATMs per 100,000 adults, each year.
SELECT year::varchar AS year,
       max(median) FILTER (WHERE metric = 'atms_per_100k_adults') AS "ATMs",
       max(median) FILTER (WHERE metric = 'branches_per_100k_adults') AS "Commercial bank branches"
FROM trends
WHERE metric IN ('atms_per_100k_adults', 'branches_per_100k_adults')
GROUP BY year
ORDER BY year
