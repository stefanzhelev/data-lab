-- Chart 5: average low-carbon share of electricity (%) per decade, for the 20 largest producers.
WITH top AS (
    SELECT country, electricity_generation FROM owid_energy
    WHERE year = (SELECT latest_year FROM latest) AND country <> 'World'
    ORDER BY electricity_generation DESC, country LIMIT 20
)
SELECT o.country, (floor(o.year / 10) * 10)::INTEGER::VARCHAR || 's' AS decade,
       round(avg(o.low_carbon_share_elec)) AS low_carbon_share
FROM owid_energy AS o JOIN top USING (country)
WHERE o.year <= (SELECT latest_year FROM latest)
GROUP BY o.country, decade, top.electricity_generation
ORDER BY top.electricity_generation DESC, decade
