-- split: measure
-- Section 7: for each measure, the 30 countries with the highest share of adults in the latest round,
-- highest first, in percent.
SELECT label AS measure,
       economy_name AS country,
       round(100 * value, 1) AS value
FROM last_round
QUALIFY row_number() OVER (PARTITION BY indicator ORDER BY value DESC, economy_name) <= 30
ORDER BY measure, value DESC, country
