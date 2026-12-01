SELECT max(year) AS year,
       round(arg_max(gw, year) FILTER (WHERE technology = 'Solar PV')) AS solar,
       round(arg_max(gw, year) FILTER (WHERE technology = 'Onshore wind') + arg_max(gw, year) FILTER (WHERE technology = 'Offshore wind')) AS wind,
       round(arg_max(gw, year) FILTER (WHERE technology = 'Hydro')) AS hydro
FROM rw_cap WHERE geo = 'EU27_2020'
