-- Section 5: the median women-to-men ratio of each product over the countries reporting both sexes,
-- each year from 2014 (when at least ~20 countries do).
SELECT year::varchar AS year,
       round(median(female_to_male) FILTER (WHERE product = 'deposit_accounts'), 3) AS "Deposit accounts",
       round(median(female_to_male) FILTER (WHERE product = 'depositors'), 3) AS "Depositors",
       round(median(female_to_male) FILTER (WHERE product = 'loan_accounts'), 3) AS "Loan accounts",
       round(median(female_to_male) FILTER (WHERE product = 'borrowers'), 3) AS "Borrowers"
FROM gender
WHERE year >= 2014
GROUP BY year
ORDER BY year
