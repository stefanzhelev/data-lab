-- Section 7: every country, its latest value (from the last three years) of the headline metrics.
SELECT country_name AS country,
       max(year) AS latest_year,
       round(max(value) FILTER (WHERE metric = 'atms_per_100k_adults'), 1) AS atms,
       round(max(value) FILTER (WHERE metric = 'branches_per_100k_adults'), 1) AS branches,
       round(max(value) FILTER (WHERE metric = 'deposit_accounts_per_1k_adults')) AS deposit_accounts,
       round(max(value) FILTER (WHERE metric = 'loan_accounts_per_1k_adults')) AS loan_accounts,
       round(max(value) FILTER (WHERE metric = 'deposits_pct_gdp'), 1) AS deposits_gdp,
       round(max(value) FILTER (WHERE metric = 'loans_pct_gdp'), 1) AS loans_gdp,
       round(max(value) FILTER (WHERE metric = 'mm_accounts_per_1k_adults')) AS mm_accounts,
       round(max(value) FILTER (WHERE metric = 'mib_transactions_per_1k_adults')) AS mib_transactions
FROM latest
WHERE section <> 'gender'
GROUP BY country_name
ORDER BY country
