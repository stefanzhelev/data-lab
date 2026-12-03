-- split: country
-- Section 6: one country, each year it reports: commercial bank branches and ATMs per 100,000 adults
-- with the median country's, and accounts and cards per 1,000 adults. One file per country for both
-- charts, so the dropdown's countries are the same for each.
WITH c AS (
    SELECT country_name, year,
           max(value) FILTER (WHERE metric = 'atms_per_100k_adults') AS atms,
           max(value) FILTER (WHERE metric = 'branches_per_100k_adults') AS branches,
           max(value) FILTER (WHERE metric = 'deposit_accounts_per_1k_adults') AS deposit_accounts,
           max(value) FILTER (WHERE metric = 'debit_cards_per_1k_adults') AS debit_cards,
           max(value) FILTER (WHERE metric = 'loan_accounts_per_1k_adults') AS loan_accounts,
           max(value) FILTER (WHERE metric = 'mm_accounts_per_1k_adults') AS mm_accounts
    FROM metrics
    WHERE metric IN ('atms_per_100k_adults', 'branches_per_100k_adults', 'deposit_accounts_per_1k_adults',
                     'debit_cards_per_1k_adults', 'loan_accounts_per_1k_adults', 'mm_accounts_per_1k_adults')
    GROUP BY country_name, year
)
SELECT c.country_name AS country,
       c.year::varchar AS year,
       round(c.atms, 1) AS "ATMs",
       round(c.branches, 1) AS "Branches",
       round(median_of('atms_per_100k_adults', c.year), 1) AS "ATMs, median country",
       round(median_of('branches_per_100k_adults', c.year), 1) AS "Branches, median country",
       round(c.deposit_accounts) AS "Deposit accounts",
       round(c.debit_cards) AS "Debit cards",
       round(c.loan_accounts) AS "Loan accounts",
       round(c.mm_accounts) AS "Mobile money accounts"
FROM c
ORDER BY country, year
