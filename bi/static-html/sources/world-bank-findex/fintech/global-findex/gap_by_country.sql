-- split: split
-- Section 3: for each split of the adults, the 30 countries with the widest gap in account ownership
-- in the latest round: each group's share in percent, widest gap first. The columns are the same in
-- every file (the better-served group, the other); gap_options names the groups of each split.
WITH g AS (
    SELECT * FROM gaps
    WHERE kind = 'country' AND indicator = 'account_t_d' AND wave = (SELECT last_wave FROM rounds)
    QUALIFY row_number() OVER (PARTITION BY split ORDER BY gap_pp DESC, economy_name) <= 30
)
SELECT split_label AS split,
       economy_name AS country,
       round(100 * reference_value, 1) AS better_served,
       round(100 * focus_value, 1) AS other
FROM g
ORDER BY split, gap_pp DESC, country
