-- split: country
-- Section 2: one country's share of enterprises using AI per survey year, overall and by size class,
-- next to the EU's (the series in the order of eu_by_size, so they keep their colours).
SELECT c.geo_name AS country,
       c.year::varchar AS year,
       c.large_ai_pct AS "Large (250+)",
       c.medium_ai_pct AS "Medium (50-249)",
       c.small_ai_pct AS "Small (10-49)",
       c.enterprises_ai_pct AS "All (10+)",
       eu.enterprises_ai_pct AS "EU, all (10+)"
FROM countries AS c
JOIN eu USING (year)
WHERE c.enterprises_ai_pct IS NOT NULL
ORDER BY country, year
