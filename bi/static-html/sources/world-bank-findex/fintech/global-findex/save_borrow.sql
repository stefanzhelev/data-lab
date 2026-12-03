-- Section 5: how adults in developing economies save and borrow, latest round, by income group, in
-- percent: formally (an account) or informally.
WITH e AS (
    SELECT economy, ord FROM income_groups WHERE economy <> 'HIC'
    UNION ALL SELECT 'LMY', 4
)
SELECT any_value(economy_name) AS "group",
       round(max(100 * value) FILTER (WHERE indicator = 'fin17a_17a1_d'), 1) AS "Saved in an account",
       round(max(100 * value) FILTER (WHERE indicator = 'fin17c'), 1) AS "Saved in a savings club or with someone",
       round(max(100 * value) FILTER (WHERE indicator = 'fin22a_22a1_22g_d'), 1) AS "Borrowed from a bank, card or mobile money",
       round(max(100 * value) FILTER (WHERE indicator = 'fin22b'), 1) AS "Borrowed from family or friends"
FROM indicators
JOIN e USING (economy)
WHERE wave = (SELECT last_wave FROM rounds)
GROUP BY economy, ord
ORDER BY ord
