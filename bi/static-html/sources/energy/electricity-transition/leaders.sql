-- Chart 3: the 15 countries (at least 10 TWh a year) with the highest wind + solar share (%).
SELECT country,
       round((wind_electricity + solar_electricity) / electricity_generation * 100, 1) AS wind_solar_share
FROM owid_energy
WHERE year = (SELECT latest_year FROM latest) AND country <> 'World' AND electricity_generation >= 10
ORDER BY wind_solar_share DESC, country
LIMIT 15
