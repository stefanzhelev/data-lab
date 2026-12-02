-- Section 7: every site, with its figures on the snapshot date and the last planned ones.
SELECT h100e_rank, data_center, country, coalesce(owner, '') AS owner, coalesce(users, '') AS users,
       round(current_it_power_mw) AS it_power_mw,
       round(current_h100e / 1000, 1) AS h100e_thousands,
       round(current_capex_busd, 1) AS capex_busd,
       strftime(first_operational_date, '%Y-%m') AS first_power,
       round(planned_it_power_mw) AS planned_it_power_mw,
       strftime(planned_as_of, '%Y-%m') AS planned_by
FROM data_centers
ORDER BY h100e_rank, data_center
