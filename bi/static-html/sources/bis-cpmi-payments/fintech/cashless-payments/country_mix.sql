-- split: country
-- Section 6: one country, by year: how its cashless payments were made, in % of their number. One
-- file per country.
SELECT country_name AS country,
       year::varchar AS year,
       round(max(number_share_pct) FILTER (WHERE instrument = 'E'), 1) AS "Cards and e-money",
       round(max(number_share_pct) FILTER (WHERE instrument = 'B'), 1) AS "Credit transfers",
       round(max(number_share_pct) FILTER (WHERE instrument = 'C'), 1) AS "Direct debits",
       round(max(number_share_pct) FILTER (WHERE instrument = 'D'), 1) AS "Cheques",
       round(max(number_share_pct) FILTER (WHERE instrument = 'J'), 1) AS "Other"
FROM instruments
WHERE level = 'instrument' AND kind = 'country'
GROUP BY ALL
HAVING count(number_share_pct) > 0
ORDER BY country, year
