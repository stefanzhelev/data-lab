-- Net maximum electrical capacity, GW.
PIVOT (
    SELECT year, CASE siec WHEN 'C0000' THEN 'Coal' WHEN 'G3000' THEN 'Gas' WHEN 'O4000' THEN 'Oil' WHEN 'N9000' THEN 'Nuclear'
                           WHEN 'RA100' THEN 'Hydro' WHEN 'RA300' THEN 'Wind' WHEN 'RA420' THEN 'Solar PV'
                           WHEN 'R5000_W6000' THEN 'Biofuels and waste' END AS technology,
           round(value / 1000, 1) AS gw
    FROM nrg_inf_epc WHERE geo = 'EU27_2020' AND siec <> 'TOTAL'
) ON technology IN ('Coal', 'Gas', 'Oil', 'Nuclear', 'Hydro', 'Wind', 'Solar PV', 'Biofuels and waste')
USING first(gw) ORDER BY year
