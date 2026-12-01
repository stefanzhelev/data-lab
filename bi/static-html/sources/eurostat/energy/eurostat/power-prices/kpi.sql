WITH eu AS (SELECT * FROM ep_hh WHERE geo = 'EU27_2020' AND tax = 'I_TAX' AND currency = 'EUR')
SELECT max(semester) AS semester,
       round(arg_max(value, date), 4) AS household,
       round(arg_max(value, date) / (SELECT value FROM eu WHERE date = (SELECT max(date) FROM eu) - INTERVAL 1 YEAR) - 1, 4) AS yoy,
       (SELECT round(arg_max(value, date), 4) FROM nrg_pc_205 WHERE geo = 'EU27_2020') AS business
FROM eu
