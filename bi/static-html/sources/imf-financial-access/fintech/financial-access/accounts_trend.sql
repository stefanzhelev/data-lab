-- Section 2: the median country's deposit accounts, debit cards, loan accounts and credit cards at
-- commercial banks per 1,000 adults, each year (from 2006, when at least ~70 countries report each).
SELECT year::varchar AS year,
       max(median) FILTER (WHERE metric = 'deposit_accounts_per_1k_adults') AS "Deposit accounts",
       max(median) FILTER (WHERE metric = 'debit_cards_per_1k_adults') AS "Debit cards",
       max(median) FILTER (WHERE metric = 'loan_accounts_per_1k_adults') AS "Loan accounts",
       max(median) FILTER (WHERE metric = 'credit_cards_per_1k_adults') AS "Credit cards"
FROM trends
WHERE year >= 2006
GROUP BY year
ORDER BY year
