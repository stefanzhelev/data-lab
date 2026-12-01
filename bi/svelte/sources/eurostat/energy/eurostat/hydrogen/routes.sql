PIVOT (SELECT year::VARCHAR AS year, route, round(pj, 1) AS pj FROM h2 WHERE geo = 'EU27_2020' AND pj > 0)
ON route USING first(pj) ORDER BY year
