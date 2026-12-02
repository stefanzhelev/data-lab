-- split: data_center
-- Section 5: one site's timeline (the dropdown): every dated row, its IT power (MW), H100 equivalents
-- (thousands), capital cost ($bn) and what was seen or announced. Epoch's notes link their sources in
-- markdown, [text](url): the link text is kept, the URL left out (the table has no room for it).
SELECT data_center,
       strftime(event_date, '%Y-%m-%d') AS date,
       round(it_power_mw) AS it_power_mw,
       round(h100e / 1000, 1) AS h100e_thousands,
       round(capex_busd, 2) AS capex_busd,
       CASE WHEN is_planned THEN 'Planned' WHEN is_current THEN 'Current' ELSE '' END AS stage,
       regexp_replace(construction_status, '\[([^\]]*)\]\([^)]*\)', '\1', 'g') AS status
FROM timelines
ORDER BY data_center, event_date
