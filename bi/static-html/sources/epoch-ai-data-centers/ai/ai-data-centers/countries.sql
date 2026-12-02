-- Section 2: IT power per country on the snapshot date and what its sites plan to add, GW: the
-- countries with at least 0.1 GW built or planned (the rest wouldn't show at this scale).
WITH planned AS (
    SELECT country, sum(it_power_mw) AS mw FROM capacity_monthly
    WHERE month_end = (SELECT max(month_end) FROM capacity_monthly) GROUP BY country
),
now AS (
    SELECT country, sum(current_it_power_mw) AS mw FROM data_centers GROUP BY country
)
SELECT country,
       round(now.mw / 1000, 2) AS "Built",
       round(greatest(planned.mw - now.mw, 0) / 1000, 2) AS "Planned"
FROM now JOIN planned USING (country)
WHERE greatest(now.mw, planned.mw) >= 100
ORDER BY now.mw + greatest(planned.mw - now.mw, 0) DESC
