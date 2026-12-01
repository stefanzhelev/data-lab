SELECT max(b.year) AS year,
       round(arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'TOTAL' AND b.nrg_bal = 'GAE')) AS gae,
       round(arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'TOTAL' AND b.nrg_bal = 'FC_E')) AS fec,
       round((arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'RA000' AND b.nrg_bal = 'GAE'))
         / (arg_max(b.mtoe, b.year) FILTER (WHERE b.siec = 'TOTAL' AND b.nrg_bal = 'GAE')), 4) AS renewable_share,
       (SELECT round(arg_max(value, year) / 100, 4) FROM nrg_ind_ffgae WHERE geo = 'EU27_2020') AS fossil_share
FROM bal AS b WHERE b.geo = 'EU27_2020'
