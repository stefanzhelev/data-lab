-- Section 2: the 25 countries where most adults have a mobile money account in the latest round, and
-- the share with an account at a bank or similar institution (the two overlap: many have both).
WITH mm AS (
    SELECT economy, economy_name, value FROM last_round WHERE indicator = 'mobileaccount_t_d'
)
SELECT mm.economy_name AS country,
       round(100 * mm.value, 1) AS "Mobile money account",
       round(100 * fi.value, 1) AS "Bank or similar account"
FROM mm
LEFT JOIN last_round AS fi ON fi.economy = mm.economy AND fi.indicator = 'fiaccount_t_d'
ORDER BY mm.value DESC
LIMIT 25
