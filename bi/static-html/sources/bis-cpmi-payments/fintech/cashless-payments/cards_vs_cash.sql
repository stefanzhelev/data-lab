-- Section 3: card payments and cash withdrawals per inhabitant in the latest year, the countries that
-- publish both, most card payments first.
SELECT country_name AS country,
       round(card_payments_per_inhabitant) AS "Card and e-money payments",
       round(cash_withdrawals_per_inhabitant, 1) AS "Cash withdrawals"
FROM last_year
WHERE card_payments_per_inhabitant IS NOT NULL AND cash_withdrawals_per_inhabitant IS NOT NULL
ORDER BY card_payments_per_inhabitant DESC
