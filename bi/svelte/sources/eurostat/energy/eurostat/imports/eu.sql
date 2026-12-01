PIVOT (SELECT year, fuel, round(value, 1) AS value FROM imp WHERE geo = 'EU27_2020')
ON fuel IN ('All fuels', 'Solid fossil fuels', 'Natural gas', 'Oil') USING first(value) ORDER BY year
