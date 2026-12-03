-- split: country
-- Section 8: one country, by survey round: adults with an account, a bank or similar account, mobile
-- money, a digital payment, saving and borrowing in an account, in percent, and its region's account
-- share (developing region, or high income). One file per country.
WITH c AS (
    SELECT economy, economy_name, region, wave,
           max(value) FILTER (WHERE indicator = 'account_t_d') AS account,
           max(value) FILTER (WHERE indicator = 'fiaccount_t_d') AS fi,
           max(value) FILTER (WHERE indicator = 'mobileaccount_t_d') AS mm,
           max(value) FILTER (WHERE indicator = 'g20_any') AS digital,
           max(value) FILTER (WHERE indicator = 'fin17a_17a1_d') AS saved,
           max(value) FILTER (WHERE indicator = 'fin22a_22a1_22g_d') AS borrowed
    FROM indicators
    WHERE kind = 'country'
    GROUP BY ALL
),
reg AS (
    SELECT economy_name AS region, wave, value FROM indicators
    WHERE kind IN ('region', 'income group') AND indicator = 'account_t_d'
)
SELECT c.economy_name AS country,
       c.wave::varchar AS round,
       round(100 * c.account, 1) AS "Account",
       round(100 * c.fi, 1) AS "Bank or similar account",
       round(100 * c.mm, 1) AS "Mobile money account",
       round(100 * c.digital, 1) AS "Made or received a digital payment",
       round(100 * c.saved, 1) AS "Saved in an account",
       round(100 * c.borrowed, 1) AS "Borrowed from a bank, card or mobile money",
       round(100 * reg.value, 1) AS "Account, region"
FROM c
LEFT JOIN reg ON reg.region = c.region AND reg.wave = c.wave
ORDER BY country, c.wave
