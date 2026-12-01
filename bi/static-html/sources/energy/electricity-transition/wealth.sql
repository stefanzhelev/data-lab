-- Chart 4: energy per person against GDP per person, in the latest year with GDP data.
WITH g AS (SELECT max(year) AS gdp_year FROM owid_energy WHERE gdp IS NOT NULL)
SELECT country, region, year,
       round(gdp / population)   AS gdp_per_capita,
       round(energy_per_capita)  AS energy_per_capita,
       population
FROM owid_energy, g
WHERE year = g.gdp_year AND country <> 'World'
  AND gdp IS NOT NULL AND population IS NOT NULL AND energy_per_capita > 0
ORDER BY population DESC, country
