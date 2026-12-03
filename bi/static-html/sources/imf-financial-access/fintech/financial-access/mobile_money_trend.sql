-- Section 4: the median country's registered and active mobile money accounts per 1,000 adults, each
-- year, from 2012 (when at least ~30 countries report).
SELECT year::varchar AS year,
       max(median) FILTER (WHERE metric = 'mm_accounts_per_1k_adults') AS "Registered accounts",
       max(median) FILTER (WHERE metric = 'mm_active_accounts_per_1k_adults') AS "Active accounts"
FROM trends
WHERE year >= 2012
GROUP BY year
ORDER BY year
