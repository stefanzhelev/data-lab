-- Hydrogen production by member state and route, latest year, PJ; largest first.
WITH p AS (
    SELECT country, route, pj FROM h2
    WHERE member AND pj > 0 AND year = (SELECT max(year) FROM h2 WHERE geo = 'EU27_2020')
),
w AS (PIVOT p ON route USING first(round(pj, 1)))
SELECT w.* FROM w JOIN (SELECT country, sum(pj) AS total FROM p GROUP BY country) USING (country)
ORDER BY total DESC, country
