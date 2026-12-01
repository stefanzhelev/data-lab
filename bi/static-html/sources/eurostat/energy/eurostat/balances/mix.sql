-- split: country
-- Each country's (and the EU's) supply mix, % of gross available energy.
WITH f AS (
    SELECT country, year, fuel, sum(mtoe) AS mtoe FROM bal
    WHERE nrg_bal = 'GAE' AND fuel IS NOT NULL GROUP BY ALL
)
PIVOT (
    SELECT country, year, fuel, round(100 * mtoe / sum(mtoe) OVER (PARTITION BY country, year), 1) AS share FROM f
) ON fuel IN ('Solid fossil fuels', 'Natural gas', 'Oil', 'Nuclear', 'Renewables and biofuels', 'Non-renewable waste')
USING first(share) ORDER BY country, year
