-- Consumption by calendar month for the last six years, PJ: one column per year.
WITH p AS (
    PIVOT (
        SELECT month(month) AS month_of_year, strftime(month, '%b') AS month_name, year(month)::VARCHAR AS year, round(pj, 1) AS pj
        FROM gas
        WHERE geo = 'EU27_2020' AND flow = 'Inland consumption'
          AND year(month) > (SELECT max(year(month)) FROM gas WHERE geo = 'EU27_2020') - 6
    ) ON year USING first(pj)
)
SELECT * EXCLUDE (month_of_year) FROM p ORDER BY month_of_year
