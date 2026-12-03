-- Section 5: per country, the latest year (from the last three) with both sexes: households' deposit
-- accounts and loan accounts at commercial banks per adult woman over per adult man (1 = parity),
-- lowest deposit ratio first.
WITH g AS (
    SELECT * FROM gender
    WHERE year >= (SELECT recent_from FROM years)
    QUALIFY year = max(year) OVER (PARTITION BY country, product)
)
SELECT country_name AS country,
       round(max(female_to_male) FILTER (WHERE product = 'deposit_accounts'), 3) AS "Deposit accounts",
       round(max(female_to_male) FILTER (WHERE product = 'loan_accounts'), 3) AS "Loan accounts"
FROM g
GROUP BY country_name
HAVING "Deposit accounts" IS NOT NULL
ORDER BY "Deposit accounts", country
