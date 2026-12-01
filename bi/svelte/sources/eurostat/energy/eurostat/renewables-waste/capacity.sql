PIVOT (SELECT year, technology, round(gw, 1) AS gw FROM rw_cap WHERE geo = 'EU27_2020')
ON technology IN ('Hydro', 'Onshore wind', 'Offshore wind', 'Solar PV', 'Geothermal', 'Solid biofuels', 'Biogases', 'Waste')
USING first(gw) ORDER BY year
