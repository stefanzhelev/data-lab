-- Section 6: phones, the internet and accounts, latest round, by region (high-income economies
-- included: these questions were asked everywhere), in percent.
SELECT economy_name AS region,
       round(max(100 * value) FILTER (WHERE indicator = 'con1'), 1) AS "Owns a mobile phone",
       round(max(100 * value) FILTER (WHERE indicator = 'con9a'), 1) AS "Main phone is a smartphone",
       round(max(100 * value) FILTER (WHERE indicator = 'internet'), 1) AS "Used the internet",
       round(max(100 * value) FILTER (WHERE indicator = 'account_t_d'), 1) AS "Has an account"
FROM indicators
JOIN regions USING (economy)
WHERE wave = (SELECT last_wave FROM rounds)
GROUP BY economy_name, ord
ORDER BY ord
