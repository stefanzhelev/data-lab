-- Section 4: in developing economies, adults who made or received a digital payment, in percent, by
-- round from 2014. Its two halves ("made", "received") are left out: "made" falls from 2021 to 2024
-- while the whole rises, which looks like a change in the questions rather than in payments.
SELECT wave::varchar AS round,
       round(100 * value, 1) AS "Made or received a digital payment"
FROM indicators
WHERE economy = 'LMY' AND indicator = 'g20_any'
ORDER BY wave
