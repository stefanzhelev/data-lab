-- Section 4: banknotes and coins in circulation in % of GDP by year: the four economies with the
-- most cash and the four with the least in the latest year.
WITH ranked AS (
    SELECT country,
           row_number() OVER (ORDER BY cash_pct_gdp DESC) AS hi,
           row_number() OVER (ORDER BY cash_pct_gdp) AS lo
    FROM last_year WHERE cash_pct_gdp IS NOT NULL
)
PIVOT (
    SELECT year::varchar AS year, country_name, round(cash_pct_gdp, 1) AS v
    FROM countries SEMI JOIN (SELECT country FROM ranked WHERE hi <= 4 OR lo <= 4) USING (country)
)
ON country_name USING max(v)
ORDER BY year
