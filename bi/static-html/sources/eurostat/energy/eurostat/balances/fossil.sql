SELECT c.country, round(f.value, 1) AS value FROM nrg_ind_ffgae AS f JOIN countries AS c USING (geo)
WHERE c.member AND f.year = (SELECT max(year) FROM nrg_ind_ffgae WHERE geo = 'EU27_2020')
ORDER BY f.value DESC, c.country
