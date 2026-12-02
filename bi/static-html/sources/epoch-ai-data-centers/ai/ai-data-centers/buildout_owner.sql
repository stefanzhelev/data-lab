-- split: metric
-- Section 1: the sites' capacity at each month end by chip owner, in one of three measures (the
-- buttons). One column per owner group, largest first, "Other owners" last.
WITH t AS (
    SELECT m.metric, c.month, owner_group(c.owner) AS owner_group,
           round(sum(measure(m.metric, c.it_power_mw, c.h100e, c.capex_busd)), 3) AS v
    FROM monthly AS c, metrics AS m
    GROUP BY ALL
)
PIVOT t ON owner_group USING first(v) GROUP BY metric, month ORDER BY metric, month
