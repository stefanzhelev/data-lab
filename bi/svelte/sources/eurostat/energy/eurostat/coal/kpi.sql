SELECT max(year) AS year,
       round(arg_max(mt, year) FILTER (WHERE coal = 'Hard coal' AND flow = 'Inland consumption'), 1) AS hard,
       round(arg_max(mt, year) FILTER (WHERE coal = 'Brown coal' AND flow = 'Inland consumption'), 1) AS brown,
       round(arg_max(mt, year) FILTER (WHERE coal = 'Hard coal' AND flow = 'Imports'), 1) AS hard_imports
FROM coal WHERE geo = 'EU27_2020'
