-- The headline numbers, one row: the sites' figures on the snapshot date and planned for the end of 2028.
SELECT
    strftime((SELECT d FROM snapshot), '%-d %b %Y') AS as_of,
    strftime((SELECT d FROM snapshot), '%Y-%m-%d') AS as_of_iso,
    count(*) AS sites,
    count(DISTINCT country) AS countries,
    round(sum(current_it_power_mw) / 1000, 2) AS it_power_gw,
    round(sum(current_h100e) / 1e6, 2) AS h100e_millions,
    round(sum(current_capex_busd), 0) AS capex_busd,
    round(sum(current_it_power_mw) FILTER (WHERE country = 'United States') / sum(current_it_power_mw), 3) AS us_share,
    (SELECT round(sum(it_power_mw) / 1000, 1) FROM capacity_monthly WHERE month_end = DATE '2028-12-31') AS planned_2028_gw
FROM data_centers
