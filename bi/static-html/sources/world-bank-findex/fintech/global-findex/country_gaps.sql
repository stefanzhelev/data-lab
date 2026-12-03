-- split: country
-- Section 8: one country, the latest round it was surveyed in: account ownership in the two groups of
-- each split of the adults ("Men vs women"), in percent. Burundi and South Sudan publish no splits.
SELECT economy_name AS country,
       reference_label || ' vs ' || lower(focus_label) AS groups,
       round(100 * reference_value, 1) AS "Better-served group",
       round(100 * focus_value, 1) AS "Other group"
FROM gaps
WHERE kind = 'country' AND indicator = 'account_t_d'
QUALIFY wave = max(wave) OVER (PARTITION BY economy)
ORDER BY country, CASE split WHEN 'gender' THEN 1 WHEN 'income' THEN 2 WHEN 'age_cat' THEN 3
                             WHEN 'education' THEN 4 WHEN 'laborforce' THEN 5 ELSE 6 END
