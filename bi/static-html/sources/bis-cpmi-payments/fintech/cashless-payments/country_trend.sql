-- split: country
-- Section 6: one country, by year: cashless payments, card payments, fast payments and cash
-- withdrawals per inhabitant. One file per country.
SELECT country_name AS country,
       year::varchar AS year,
       round(cashless_per_inhabitant) AS "Cashless payments",
       round(card_payments_per_inhabitant) AS "Card and e-money payments",
       round(fast_per_inhabitant) AS "Fast payments",
       round(cash_withdrawals_per_inhabitant, 1) AS "Cash withdrawals"
FROM countries
WHERE kind = 'country'
  AND coalesce(cashless_per_inhabitant, card_payments_per_inhabitant, fast_per_inhabitant, cash_withdrawals_per_inhabitant) IS NOT NULL
ORDER BY country, year
