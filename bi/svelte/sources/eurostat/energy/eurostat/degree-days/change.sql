-- Change in degree days a year by member state, last ten years against the 1980s.
WITH last AS (SELECT max(year) AS y FROM dd)
SELECT country,
       round(avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year > (SELECT y FROM last) - 10)
             - avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year BETWEEN 1980 AND 1989)) AS "Heating degree days",
       round(avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year > (SELECT y FROM last) - 10)
             - avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year BETWEEN 1980 AND 1989)) AS "Cooling degree days"
FROM dd WHERE member GROUP BY country ORDER BY country
