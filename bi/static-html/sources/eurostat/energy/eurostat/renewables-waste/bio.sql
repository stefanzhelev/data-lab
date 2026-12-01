-- Primary production of renewables other than hydro, wind and solar power, PJ.
PIVOT (
    SELECT year, CASE siec WHEN 'R5110-5150_W6000RI' THEN 'Solid biofuels' WHEN 'R5200' THEN 'Liquid biofuels'
                           WHEN 'R5300' THEN 'Biogases' WHEN 'RA600' THEN 'Ambient heat (heat pumps)'
                           WHEN 'RA410' THEN 'Solar thermal' WHEN 'RA200' THEN 'Geothermal'
                           WHEN 'W6210' THEN 'Renewable municipal waste' END AS source,
           round(value / 1000) AS pj
    FROM nrg_cb_rw WHERE geo = 'EU27_2020'
) ON source IN ('Solid biofuels', 'Liquid biofuels', 'Biogases', 'Ambient heat (heat pumps)', 'Solar thermal', 'Geothermal', 'Renewable municipal waste')
USING first(pj) ORDER BY year
