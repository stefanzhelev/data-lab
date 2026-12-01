SELECT c.country, round(b.value) AS mw FROM nrg_inf_bt AS b JOIN countries AS c USING (geo)
WHERE c.member AND b.value > 0 AND b.year = (SELECT max(year) FROM nrg_inf_bt WHERE geo = 'EU27_2020')
ORDER BY mw DESC, c.country
