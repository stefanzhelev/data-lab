-- split: metric
-- Section 3: for each metric (but the gender ones), the 30 countries with the highest latest value
-- (from the last three years), highest first. The metric is its label and unit, the dropdown's text.
SELECT label || ' ' || unit AS metric,
       country_name AS country,
       round(value, 2) AS value
FROM latest
WHERE section <> 'gender'
QUALIFY row_number() OVER (PARTITION BY metric ORDER BY value DESC, country_name) <= 30
ORDER BY CASE section WHEN 'access' THEN 1 WHEN 'use' THEN 2 ELSE 3 END, metric, value DESC, country
