-- Final energy consumption by sector, Mtoe.
PIVOT (
    SELECT year, CASE nrg_bal WHEN 'FC_IND_E' THEN 'Industry' WHEN 'FC_TRA_E' THEN 'Transport'
                              WHEN 'FC_OTH_HH_E' THEN 'Households' WHEN 'FC_OTH_CP_E' THEN 'Services'
                              WHEN 'FC_OTH_AF_E' THEN 'Agriculture and forestry' END AS sector,
           round(mtoe, 1) AS mtoe
    FROM bal WHERE geo = 'EU27_2020' AND siec = 'TOTAL'
      AND nrg_bal IN ('FC_IND_E', 'FC_TRA_E', 'FC_OTH_HH_E', 'FC_OTH_CP_E', 'FC_OTH_AF_E')
) ON sector IN ('Industry', 'Transport', 'Households', 'Services', 'Agriculture and forestry')
USING first(mtoe) ORDER BY year
