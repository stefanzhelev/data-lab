-- split: country
-- Section 4: one country over time: its share of worldwide Claude.ai usage and its use-case mix, %.
-- Every country published in at least two periods; periods it isn't in are left out.
WITH c AS (
    SELECT * FROM country_usage
    WHERE iso_alpha_3 IN (SELECT iso_alpha_3 FROM country_usage GROUP BY ALL HAVING count(*) >= 2)
)
SELECT c.country_name AS country, p.period,
       round(c.usage_pct, 2)               AS usage_pct,
       round(c.use_case_work_pct, 1)       AS "Work",
       round(c.use_case_personal_pct, 1)   AS "Personal",
       round(c.use_case_coursework_pct, 1) AS "Coursework"
FROM c JOIN periods AS p USING (date_start)
ORDER BY country, p.date_start
