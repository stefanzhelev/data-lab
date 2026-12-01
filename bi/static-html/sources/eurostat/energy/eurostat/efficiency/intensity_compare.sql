-- split: country
-- Each member state's intensity next to the EU's.
SELECT c.country, c.year, round(c.value, 1) AS value, round(e.value, 1) AS eu
FROM ei AS c LEFT JOIN ei AS e ON e.country = 'EU-27' AND e.year = c.year
WHERE c.member ORDER BY c.country, c.year
