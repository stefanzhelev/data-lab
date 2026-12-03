-- Section 5: cheques in % of the number of cashless payments by year, the six countries where they
-- were most used in the first year.
WITH top AS (
    SELECT country FROM countries
    WHERE year = (SELECT first_year FROM years) AND cheque_share_pct IS NOT NULL
    ORDER BY cheque_share_pct DESC LIMIT 6
)
PIVOT (
    SELECT year::varchar AS year, country_name, round(cheque_share_pct, 1) AS v
    FROM countries SEMI JOIN top USING (country)
)
ON country_name USING max(v)
ORDER BY year
