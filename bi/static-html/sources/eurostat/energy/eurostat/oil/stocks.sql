SELECT c.country, round(s.value) AS days
FROM nrg_stk_oem AS s JOIN countries AS c USING (geo)
WHERE c.member
QUALIFY s.month = max(s.month) OVER (PARTITION BY c.country)
ORDER BY days DESC, c.country
