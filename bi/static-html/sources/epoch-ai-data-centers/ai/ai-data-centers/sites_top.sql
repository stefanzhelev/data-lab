-- Section 4: the 20 largest sites by IT power on the snapshot date, and what each plans to add, MW.
SELECT data_center,
       round(current_it_power_mw) AS "Built",
       round(greatest(coalesce(planned_it_power_mw, 0) - current_it_power_mw, 0)) AS "Planned"
FROM data_centers
ORDER BY current_it_power_mw DESC, data_center
LIMIT 20
