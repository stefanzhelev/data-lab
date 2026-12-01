PIVOT (SELECT year, sector, round(value, 1) AS value FROM ren WHERE geo = 'EU27_2020')
ON sector IN ('Overall', 'Electricity', 'Heating and cooling', 'Transport') USING first(value) ORDER BY year
