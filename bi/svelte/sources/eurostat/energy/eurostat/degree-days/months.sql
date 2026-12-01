-- Degree days by calendar month, the 1980s against the last ten years.
WITH m AS (SELECT month, indic_nrg, value FROM nrg_chdd_m WHERE geo = 'EU27_2020'),
     last AS (SELECT max(year(month)) AS y FROM m),
     a AS (
        SELECT month(month) AS month_of_year, strftime(month, '%b') AS month_name,
               CASE indic_nrg WHEN 'HDD' THEN 'Heating' ELSE 'Cooling' END || ' · ' ||
               CASE WHEN year(month) BETWEEN 1980 AND 1989 THEN '1980s' ELSE 'last 10 years' END AS series,
               round(avg(value)) AS value
        FROM m WHERE year(month) BETWEEN 1980 AND 1989 OR year(month) > (SELECT y FROM last) - 10
        GROUP BY ALL
     ),
     p AS (PIVOT a ON series IN ('Heating · 1980s', 'Heating · last 10 years', 'Cooling · 1980s', 'Cooling · last 10 years') USING first(value))
SELECT * EXCLUDE (month_of_year) FROM p ORDER BY month_of_year
