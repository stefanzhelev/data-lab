WITH k AS (
    SELECT max(year) AS year,
           arg_max(value, year) FILTER (WHERE nrg_bal = 'PEC_EED') AS pec,
           arg_max(value, year) FILTER (WHERE nrg_bal = 'FEC_EED') AS fec,
           arg_max(value, year) FILTER (WHERE nrg_bal = 'PEC_DT2030') AS pec_gap,
           arg_max(value, year) FILTER (WHERE nrg_bal = 'FEC_DT2030') AS fec_gap
    FROM eff WHERE geo = 'EU27_2020'
)
SELECT year, round(pec, 1) AS pec, round(fec, 1) AS fec, round(pec_gap, 1) AS pec_gap, round(fec_gap, 1) AS fec_gap,
       round(pec - pec_gap, 1) AS pec_target, round(fec - fec_gap, 1) AS fec_target
FROM k
