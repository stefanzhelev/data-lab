-- Section 3: IT power per chip owner on the snapshot date and planned, GW, the 15 largest by planned total.
WITH planned AS (
    SELECT owner, sum(it_power_mw) AS mw FROM capacity_monthly
    WHERE month_end = (SELECT max(month_end) FROM capacity_monthly) GROUP BY owner
),
now AS (
    SELECT coalesce(owner, 'Undisclosed') AS owner, sum(current_it_power_mw) AS mw FROM data_centers GROUP BY ALL
)
SELECT owner,
       round(now.mw / 1000, 2) AS "Built",
       round(greatest(planned.mw - now.mw, 0) / 1000, 2) AS "Planned"
FROM now JOIN planned USING (owner)
ORDER BY greatest(now.mw, planned.mw) DESC
LIMIT 15
