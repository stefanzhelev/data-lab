-- Section 6: the latest year, every country.
SELECT country, region,
       round(electricity_generation, 1) AS generation_twh,
       round(low_carbon_share_elec, 1)  AS low_carbon_share,
       round(carbon_intensity_elec)     AS carbon_intensity
FROM owid_energy
WHERE year = (SELECT latest_year FROM latest) AND country <> 'World' AND electricity_generation IS NOT NULL
ORDER BY generation_twh DESC, country
