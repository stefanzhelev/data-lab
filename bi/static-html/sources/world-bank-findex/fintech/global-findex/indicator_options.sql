-- Section 7: the dropdown's measures in the order of the themes, with how many countries have a value
-- in the latest round.
SELECT label AS measure, count(*) AS countries
FROM last_round
GROUP BY theme, theme_order, label
ORDER BY CASE theme WHEN 'account' THEN 1 WHEN 'payments' THEN 2 WHEN 'saving' THEN 3
                    WHEN 'borrowing' THEN 4 WHEN 'resilience' THEN 5 ELSE 6 END, theme_order
