-- split: metric
-- Section 2: the same by country: the United States, China, and the rest.
WITH t AS (
    SELECT m.metric, c.month,
           CASE WHEN c.country IN ('United States', 'China') THEN c.country ELSE 'Other countries' END AS country,
           round(sum(measure(m.metric, c.it_power_mw, c.h100e, c.capex_busd)), 3) AS v
    FROM monthly AS c, metrics AS m
    GROUP BY ALL
)
SELECT metric, month, "United States", "China", "Other countries"
FROM (PIVOT t ON country USING first(v) GROUP BY metric, month)
ORDER BY metric, month
