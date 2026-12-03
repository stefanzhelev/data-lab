-- Section 1: cashless payments per inhabitant, in the first year and the latest, the countries with
-- the latest year, most first.
SELECT l.country_name AS country,
       round(f.cashless_per_inhabitant) AS first_year,
       round(l.cashless_per_inhabitant) AS last_year
FROM last_year AS l
LEFT JOIN countries AS f ON f.country = l.country AND f.year = (SELECT first_year FROM years)
WHERE l.cashless_per_inhabitant IS NOT NULL
ORDER BY l.cashless_per_inhabitant DESC
