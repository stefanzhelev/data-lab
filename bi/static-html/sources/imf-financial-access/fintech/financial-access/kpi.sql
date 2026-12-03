-- The headline numbers, one row: medians over the countries reporting each metric in the latest year
-- and ten years before, and the women-to-men ratio of deposit accounts.
SELECT
    y.last_year,
    y.base_year,
    (SELECT count(DISTINCT country) FROM metrics) AS countries,
    median_of('deposit_accounts_per_1k_adults', y.last_year) AS deposit_accounts,
    median_of('deposit_accounts_per_1k_adults', y.base_year) AS deposit_accounts_base,
    median_of('branches_per_100k_adults', y.last_year) AS branches,
    (SELECT max(median) FROM trends WHERE metric = 'branches_per_100k_adults') AS branches_peak,
    (SELECT arg_max(year, median) FROM trends WHERE metric = 'branches_per_100k_adults') AS branches_peak_year,
    median_of('atms_per_100k_adults', y.last_year) AS atms,
    median_of('atms_per_100k_adults', y.base_year) AS atms_base,
    median_of('mm_accounts_per_1k_adults', y.last_year) AS mm_accounts,
    median_of('mm_accounts_per_1k_adults', y.base_year) AS mm_accounts_base,
    (SELECT countries FROM trends WHERE metric = 'mm_accounts_per_1k_adults' AND year = y.last_year) AS mm_countries,
    (SELECT median(female_to_male) FROM gender WHERE product = 'deposit_accounts' AND year = y.last_year) AS women_ratio,
    (SELECT median(female_to_male) FROM gender WHERE product = 'loan_accounts' AND year = y.last_year) AS women_loan_ratio,
    (SELECT count(*) FROM gender WHERE product = 'deposit_accounts' AND year = y.last_year) AS gender_countries
FROM years AS y
