-- Section 4: how adults pay and get paid, latest round, by developing region (high-income economies
-- were asked fewer questions in 2024, so they are left out), in percent.
SELECT economy_name AS region,
       round(max(100 * value) FILTER (WHERE indicator = 'g20_any'), 1) AS "Made or received a digital payment",
       round(max(100 * value) FILTER (WHERE indicator = 'merchant_pay'), 1) AS "Paid a merchant digitally",
       round(max(100 * value) FILTER (WHERE indicator = 'fin26b'), 1) AS "Bought something online"
FROM indicators
JOIN regions USING (economy)
WHERE wave = (SELECT last_wave FROM rounds) AND economy <> 'HIC'
GROUP BY economy_name, ord
ORDER BY ord
