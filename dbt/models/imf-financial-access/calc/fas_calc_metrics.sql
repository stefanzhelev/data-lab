-- The FAS series this pipeline models, each a metric with a key, a short label and its unit: of the
-- survey's ~190 published series, the headline ones the IMF also normalises (per adults, per area, % of GDP),
-- so countries can be compared. A series is FAS's indicator x sector (the kind of institution) x
-- counterparty sector x sex x transformation. Commercial banks are "deposit-taking corporations, except
-- the central bank" (COMBANK); the gender metrics are of households (S14) at commercial banks.
-- max_plausible is a ceiling above which a value is a reporting or scaling error, not a fact (FAS has
-- loans of trillions of % of GDP, and mobile money transactions of 400,000% of GDP): stocks and mobile
-- money at 1,000% of GDP (Hong Kong's deposits, the highest real value, are ~500%), mobile and internet
-- banking payments at 10,000% (they can be several times GDP). Counts have none.
select * replace (max_plausible::double as max_plausible)
from (values
    -- access: where people can reach a financial service
    ('access', 'atms_per_100k_adults', 'ATMs', 'per 100,000 adults', 'FA18', '_Z', '_Z', '_T', 'PHTADLT_NUM', null),
    ('access', 'atms_per_1k_km2', 'ATMs', 'per 1,000 km²', 'FA18', '_Z', '_Z', '_T', 'PTKM2_NUM', null),
    ('access', 'branches_per_100k_adults', 'Commercial bank branches', 'per 100,000 adults', 'FA22', 'COMBANK', '_Z', '_T', 'PHTADLT_NUM', null),
    ('access', 'branches_per_1k_km2', 'Commercial bank branches', 'per 1,000 km²', 'FA22', 'COMBANK', '_Z', '_T', 'PTKM2_NUM', null),
    ('access', 'mm_agents_per_100k_adults', 'Active mobile money agents', 'per 100,000 adults', 'FA5', '_Z', '_Z', '_T', 'PHTADLT_NUM', null),
    -- use: accounts, loans and cards at commercial banks
    ('use', 'deposit_accounts_per_1k_adults', 'Deposit accounts', 'per 1,000 adults', 'FA30', 'COMBANK', '_Z', '_T', 'PTADLT_NUM', null),
    ('use', 'depositors_per_1k_adults', 'Depositors', 'per 1,000 adults', 'FA29', 'COMBANK', '_Z', '_T', 'PTADLT_NUM', null),
    ('use', 'loan_accounts_per_1k_adults', 'Loan accounts', 'per 1,000 adults', 'LOANACC', 'COMBANK', '_Z', '_T', 'PTADLT_NUM', null),
    ('use', 'borrowers_per_1k_adults', 'Borrowers', 'per 1,000 adults', 'FA21', 'COMBANK', '_Z', '_T', 'PTADLT_NUM', null),
    ('use', 'deposits_pct_gdp', 'Deposits', '% of GDP', 'OUTD', 'COMBANK', '_Z', '_T', 'POGDP', 1000),
    ('use', 'loans_pct_gdp', 'Loans', '% of GDP', 'OUTL', 'COMBANK', '_Z', '_T', 'POGDP', 1000),
    ('use', 'household_loans_pct_gdp', 'Loans to households', '% of GDP', 'OUTL', 'COMBANK', 'S14', '_T', 'POGDP', 1000),
    ('use', 'sme_loans_pct_gdp', 'Loans to SMEs', '% of GDP', 'OUTL', 'COMBANK', 'SMES', '_T', 'POGDP', 1000),
    ('use', 'debit_cards_per_1k_adults', 'Debit cards', 'per 1,000 adults', 'FA25', '_Z', '_Z', '_T', 'PTADLT_NUM', null),
    ('use', 'credit_cards_per_1k_adults', 'Credit cards', 'per 1,000 adults', 'FA24', '_Z', '_Z', '_T', 'PTADLT_NUM', null),
    -- digital: mobile money, and mobile and internet banking
    ('digital', 'mm_accounts_per_1k_adults', 'Registered mobile money accounts', 'per 1,000 adults', 'FA67', '_Z', '_Z', '_T', 'PTADLT_NUM', null),
    ('digital', 'mm_active_accounts_per_1k_adults', 'Active mobile money accounts', 'per 1,000 adults', 'FA63', '_Z', '_Z', '_T', 'PTADLT_NUM', null),
    ('digital', 'mm_transactions_per_1k_adults', 'Mobile money transactions', 'per 1,000 adults', 'FA66', '_Z', '_Z', '_T', 'PTADLT_NUM', null),
    ('digital', 'mm_transactions_pct_gdp', 'Value of mobile money transactions', '% of GDP', 'FA65', '_Z', '_Z', '_T', 'POGDP', 1000),
    ('digital', 'mm_balances_pct_gdp', 'Mobile money balances', '% of GDP', 'FA64', '_Z', '_Z', '_T', 'POGDP', 1000),
    ('digital', 'mib_transactions_per_1k_adults', 'Mobile and internet banking transactions', 'per 1,000 adults', 'FA35', '_Z', '_Z', '_T', 'PTADLT_NUM', null),
    ('digital', 'mib_transactions_pct_gdp', 'Value of mobile and internet banking transactions', '% of GDP', 'FA35', '_Z', '_Z', '_T', 'POGDP', 10000),
    -- gender: households at commercial banks, by sex
    ('gender', 'deposit_accounts_female_per_1k', 'Deposit accounts, women', 'per 1,000 adult women', 'FA30', 'COMBANK', 'S14', 'F', 'PTADLT_NUM', null),
    ('gender', 'deposit_accounts_male_per_1k', 'Deposit accounts, men', 'per 1,000 adult men', 'FA30', 'COMBANK', 'S14', 'M', 'PTADLT_NUM', null),
    ('gender', 'depositors_female_per_1k', 'Depositors, women', 'per 1,000 adult women', 'FA29', 'COMBANK', 'S14', 'F', 'PTADLT_NUM', null),
    ('gender', 'depositors_male_per_1k', 'Depositors, men', 'per 1,000 adult men', 'FA29', 'COMBANK', 'S14', 'M', 'PTADLT_NUM', null),
    ('gender', 'loan_accounts_female_per_1k', 'Loan accounts, women', 'per 1,000 adult women', 'LOANACC', 'COMBANK', 'S14', 'F', 'PTADLT_NUM', null),
    ('gender', 'loan_accounts_male_per_1k', 'Loan accounts, men', 'per 1,000 adult men', 'LOANACC', 'COMBANK', 'S14', 'M', 'PTADLT_NUM', null),
    ('gender', 'borrowers_female_per_1k', 'Borrowers, women', 'per 1,000 adult women', 'FA21', 'COMBANK', 'S14', 'F', 'PTADLT_NUM', null),
    ('gender', 'borrowers_male_per_1k', 'Borrowers, men', 'per 1,000 adult men', 'FA21', 'COMBANK', 'S14', 'M', 'PTADLT_NUM', null)
) as t(section, metric, label, unit, indicator, sector, counterparty_sector, sex, transformation, max_plausible)
