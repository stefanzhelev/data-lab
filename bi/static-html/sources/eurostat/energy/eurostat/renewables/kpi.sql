SELECT max(year) AS year,
       round(arg_max(value, year) FILTER (WHERE nrg_bal = 'REN') / 100, 4)         AS overall,
       round(arg_max(value, year) FILTER (WHERE nrg_bal = 'REN_ELC') / 100, 4)     AS electricity,
       round(arg_max(value, year) FILTER (WHERE nrg_bal = 'REN_HEAT_CL') / 100, 4) AS heating,
       round(arg_max(value, year) FILTER (WHERE nrg_bal = 'REN_TRA') / 100, 4)     AS transport
FROM ren WHERE geo = 'EU27_2020'
