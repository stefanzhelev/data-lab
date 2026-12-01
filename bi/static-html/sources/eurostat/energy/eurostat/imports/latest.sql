SELECT country, round(value, 1) AS value FROM imp
WHERE member AND fuel = 'All fuels' AND year = (SELECT max(year) FROM imp WHERE geo = 'EU27_2020')
ORDER BY value DESC, country
