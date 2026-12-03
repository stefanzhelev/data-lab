-- Section 4: the 25 countries with the most registered mobile money accounts per 1,000 adults
-- (latest value from the last three years), next to their commercial bank deposit accounts.
WITH mm AS (
    SELECT country, country_name, value FROM latest WHERE metric = 'mm_accounts_per_1k_adults'
)
SELECT mm.country_name AS country,
       round(mm.value) AS "Mobile money accounts",
       round(d.value) AS "Bank deposit accounts"
FROM mm
LEFT JOIN latest AS d ON d.country = mm.country AND d.metric = 'deposit_accounts_per_1k_adults'
ORDER BY mm.value DESC
LIMIT 25
