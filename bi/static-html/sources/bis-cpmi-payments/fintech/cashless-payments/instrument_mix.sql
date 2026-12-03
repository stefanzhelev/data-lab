-- Section 3: how the cashless payments of each country were made in the latest year, in % of their
-- number: credit transfers (fast payments among them), direct debits, cheques, cards and e-money, other.
-- The most card-reliant first.
SELECT country_name AS country,
       round(max(number_share_pct) FILTER (WHERE instrument = 'E'), 1) AS "Cards and e-money",
       round(max(number_share_pct) FILTER (WHERE instrument = 'B'), 1) AS "Credit transfers",
       round(max(number_share_pct) FILTER (WHERE instrument = 'C'), 1) AS "Direct debits",
       round(max(number_share_pct) FILTER (WHERE instrument = 'D'), 1) AS "Cheques",
       round(max(number_share_pct) FILTER (WHERE instrument = 'J'), 1) AS "Other"
FROM mix_last_year
GROUP BY country_name
HAVING count(number_share_pct) > 0
ORDER BY "Cards and e-money" DESC NULLS LAST
