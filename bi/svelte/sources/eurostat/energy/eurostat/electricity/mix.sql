-- split: country
-- Each country's generation mix in full calendar years, %.
WITH y AS (
    SELECT country, year(month) AS year, fuel, sum(twh) AS twh, count(DISTINCT month) AS months
    FROM elc WHERE fuel <> 'Total' GROUP BY ALL
),
full_years AS (SELECT country, year FROM y GROUP BY ALL HAVING max(months) = 12)
PIVOT (
    SELECT country, year, fuel, round(100 * twh / sum(twh) OVER (PARTITION BY country, year), 1) AS share
    FROM y JOIN full_years USING (country, year)
) ON fuel IN ('Coal', 'Gas', 'Oil and other', 'Nuclear', 'Hydro', 'Wind', 'Solar', 'Bioenergy')
USING first(share) ORDER BY country, year
