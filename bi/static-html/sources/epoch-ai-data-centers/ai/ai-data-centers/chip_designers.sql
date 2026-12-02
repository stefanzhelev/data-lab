-- Section 6: chips installed on the snapshot date by designer: units (thousands), H100 equivalents
-- (millions) and the share of units a company disclosed.
SELECT coalesce(designer, 'Unknown') AS designer,
       round(sum(units) / 1000) AS units_thousands,
       round(sum(h100e) / 1e6, 2) AS h100e_millions,
       round(100 * coalesce(sum(units_disclosed), 0) / sum(units), 1) AS disclosed_pct
FROM chips_monthly
WHERE month_end = (SELECT max(month_end) FROM chips_monthly WHERE NOT is_planned)
GROUP BY ALL
ORDER BY h100e_millions DESC
