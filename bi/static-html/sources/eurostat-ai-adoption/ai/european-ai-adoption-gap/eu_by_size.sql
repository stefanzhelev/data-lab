-- Section 2: the EU's share of enterprises using AI per survey year, by size class (persons employed).
SELECT year::varchar AS year,
       large_ai_pct AS "Large (250+)",
       medium_ai_pct AS "Medium (50-249)",
       small_ai_pct AS "Small (10-49)",
       enterprises_ai_pct AS "All (10+)"
FROM eu
WHERE enterprises_ai_pct IS NOT NULL
ORDER BY year
