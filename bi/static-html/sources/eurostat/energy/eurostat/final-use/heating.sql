-- Fuels used for household space heating, latest year, % (EU first, then member states).
WITH h AS (
    SELECT c.country, CASE h.siec WHEN 'SFF_P1000_S2000' THEN 'Coal and peat' WHEN 'G3000' THEN 'Natural gas'
                                 WHEN 'O4000' THEN 'Oil' WHEN 'RA000' THEN 'Renewables' WHEN 'E7000' THEN 'Electricity'
                                 WHEN 'H8000' THEN 'District heat' END AS fuel,
           h.value
    FROM nrg_d_hhq AS h JOIN countries AS c USING (geo)
    WHERE (c.member OR c.geo = 'EU27_2020') AND h.nrg_bal = 'FC_OTH_HH_E_SH'
      AND h.siec IN ('SFF_P1000_S2000', 'G3000', 'O4000', 'RA000', 'E7000', 'H8000')
      AND h.year = (SELECT max(year) FROM nrg_d_hhq WHERE geo = 'EU27_2020')
)
PIVOT (SELECT country, fuel, round(100 * value / sum(value) OVER (PARTITION BY country), 1) AS share FROM h)
ON fuel IN ('Coal and peat', 'Natural gas', 'Oil', 'Renewables', 'Electricity', 'District heat')
USING first(share) ORDER BY country <> 'EU-27', country
