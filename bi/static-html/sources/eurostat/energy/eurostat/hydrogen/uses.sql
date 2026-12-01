SELECT CASE nrg_bal WHEN 'TI_RPI_RI' THEN 'Refineries' WHEN 'TI_AMMP' THEN 'Ammonia production'
                    WHEN 'FC_NE' THEN 'Final use, non-energy' WHEN 'FC_E' THEN 'Final use, energy' END AS use,
       round(value / 1000, 1) AS pj
FROM nrg_cb_h2
WHERE geo = 'EU27_2020' AND siec = 'HYD' AND nrg_bal IN ('TI_RPI_RI', 'TI_AMMP', 'FC_NE', 'FC_E')
  AND year = (SELECT max(year) FROM nrg_cb_h2 WHERE geo = 'EU27_2020')
ORDER BY pj DESC, use
