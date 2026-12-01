SELECT c.country, round(s.value) AS value FROM nrg_inf_stcs AS s JOIN countries AS c USING (geo)
WHERE c.member AND s.value > 0 AND s.year = (SELECT max(year) FROM nrg_inf_stcs WHERE geo = 'EU27_2020')
ORDER BY s.value DESC, c.country
