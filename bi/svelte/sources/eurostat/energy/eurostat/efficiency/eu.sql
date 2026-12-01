PIVOT (
    SELECT year, CASE nrg_bal WHEN 'PEC_EED' THEN 'Primary energy consumption' ELSE 'Final energy consumption' END AS measure,
           round(value, 1) AS value
    FROM eff WHERE geo = 'EU27_2020' AND nrg_bal IN ('PEC_EED', 'FEC_EED')
) ON measure IN ('Primary energy consumption', 'Final energy consumption') USING first(value) ORDER BY year
