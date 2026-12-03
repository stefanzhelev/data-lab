-- Section 4: banknotes and coins in circulation in % of GDP in the latest year, the economies that
-- publish it (the euro area as one), highest first.
SELECT country_name AS economy, round(cash_pct_gdp, 1) AS cash_pct_gdp
FROM last_year
WHERE cash_pct_gdp IS NOT NULL
ORDER BY cash_pct_gdp DESC
