-- Section 1: cashless payments per inhabitant by year, the countries that grew fastest from the first
-- year to the latest (the six highest ratios), one column each.
WITH top AS (
    SELECT l.country
    FROM last_year AS l
    JOIN countries AS f ON f.country = l.country AND f.year = (SELECT first_year FROM years)
    WHERE l.cashless_per_inhabitant IS NOT NULL AND f.cashless_per_inhabitant IS NOT NULL
    ORDER BY l.cashless_per_inhabitant / f.cashless_per_inhabitant DESC
    LIMIT 6
)
PIVOT (
    SELECT year::varchar AS year, country_name, round(cashless_per_inhabitant) AS v
    FROM countries SEMI JOIN top USING (country)
)
ON country_name USING max(v)
ORDER BY year
