-- Heating and cooling degree days a year (two charts read this one file).
SELECT year, round(max(value) FILTER (WHERE indic_nrg = 'HDD')) AS hdd, round(max(value) FILTER (WHERE indic_nrg = 'CDD')) AS cdd
FROM dd WHERE geo = 'EU27_2020' GROUP BY year ORDER BY year
