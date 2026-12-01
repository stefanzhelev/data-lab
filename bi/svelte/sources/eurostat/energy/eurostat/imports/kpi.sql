SELECT max(year) AS year,
       round(arg_max(value, year) FILTER (WHERE fuel = 'All fuels') / 100, 4) AS total,
       round(arg_max(value, year) FILTER (WHERE fuel = 'Oil') / 100, 4) AS oil,
       round(arg_max(value, year) FILTER (WHERE fuel = 'Natural gas') / 100, 4) AS gas,
       round(arg_max(value, year) FILTER (WHERE fuel = 'Solid fossil fuels') / 100, 4) AS coal
FROM imp WHERE geo = 'EU27_2020'
