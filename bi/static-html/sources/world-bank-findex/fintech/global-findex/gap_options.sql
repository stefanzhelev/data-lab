-- Section 3: the splits of the dropdown, in the page's order, with the names of their two groups (the
-- better-served one first): the gap_by_country files' two value columns.
SELECT split_label AS split, reference_label AS better_served, focus_label AS other
FROM (SELECT DISTINCT split, split_label, reference_label, focus_label FROM gaps)
ORDER BY CASE split WHEN 'gender' THEN 1 WHEN 'income' THEN 2 WHEN 'age_cat' THEN 3
                    WHEN 'education' THEN 4 WHEN 'laborforce' THEN 5 ELSE 6 END
