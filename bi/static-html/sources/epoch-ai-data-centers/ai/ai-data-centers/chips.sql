-- Section 6: H100 equivalents (millions) installed at each month end by chip type: the seven largest
-- at the end of the plans, the rest as "Other chips".
WITH c AS (
    SELECT *, strftime(month_end, '%Y-%m') AS month FROM chips_monthly
    WHERE month_end BETWEEN DATE '2022-01-31' AND DATE '2029-12-31'
),
top AS (
    SELECT chip_type FROM c WHERE month_end = (SELECT max(month_end) FROM c)
    ORDER BY h100e DESC LIMIT 7
),
t AS (
    SELECT month,
           CASE WHEN chip_type IN (SELECT chip_type FROM top) THEN chip_type ELSE 'Other chips' END AS chip,
           round(sum(h100e) / 1e6, 3) AS v
    FROM c GROUP BY ALL
)
PIVOT t ON chip USING first(v) GROUP BY month ORDER BY month
