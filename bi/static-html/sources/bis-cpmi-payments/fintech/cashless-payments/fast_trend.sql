-- Section 2: fast (instant) payments in % of the number of cashless payments, by year, the eight
-- countries with the highest share in the latest year.
WITH top AS (
    SELECT country FROM last_year WHERE fast_share_pct IS NOT NULL
    ORDER BY fast_share_pct DESC LIMIT 8
)
PIVOT (
    SELECT year::varchar AS year, country_name, round(fast_share_pct, 1) AS v
    FROM countries SEMI JOIN top USING (country)
    WHERE year >= 2014
)
ON country_name USING max(v)
ORDER BY year
