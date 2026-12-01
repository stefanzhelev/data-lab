SELECT country, round(value, 1) AS value FROM ren
WHERE member AND nrg_bal = 'REN' AND year = (SELECT max(year) FROM ren WHERE nrg_bal = 'REN' AND member)
ORDER BY value DESC, country
