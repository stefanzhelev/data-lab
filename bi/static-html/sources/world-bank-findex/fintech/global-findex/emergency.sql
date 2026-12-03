-- Section 5: could adults come up with emergency money (1/20 of national income per person) within 30
-- days, latest round, by income group of the developing economies and in all of them, in percent of
-- adults: the four answers add up to ~100.
WITH e AS (
    SELECT economy, ord FROM income_groups WHERE economy <> 'HIC'
    UNION ALL SELECT 'LMY', 4
)
SELECT any_value(economy_name) AS "group",
       round(max(100 * value) FILTER (WHERE indicator = 'fin24aND'), 1) AS "Not difficult",
       round(max(100 * value) FILTER (WHERE indicator = 'fin24aSD'), 1) AS "Somewhat difficult",
       round(max(100 * value) FILTER (WHERE indicator = 'fin24aVD'), 1) AS "Very difficult",
       round(max(100 * value) FILTER (WHERE indicator = 'fin24aN'), 1) AS "Not possible"
FROM indicators
JOIN e USING (economy)
WHERE wave = (SELECT last_wave FROM rounds)
GROUP BY economy, ord
ORDER BY ord
