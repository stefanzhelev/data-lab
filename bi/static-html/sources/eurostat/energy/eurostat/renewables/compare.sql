-- split: country
PIVOT (SELECT country, year, sector, round(value, 1) AS value FROM ren WHERE member)
ON sector IN ('Overall', 'Electricity', 'Heating and cooling', 'Transport') USING first(value) ORDER BY country, year
