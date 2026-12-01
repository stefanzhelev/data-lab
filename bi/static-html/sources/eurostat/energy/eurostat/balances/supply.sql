-- Gross available energy by fuel, Mtoe: one column per fuel.
PIVOT (
    SELECT year, fuel, round(sum(mtoe), 1) AS mtoe FROM bal
    WHERE geo = 'EU27_2020' AND nrg_bal = 'GAE' AND fuel IS NOT NULL GROUP BY ALL
) ON fuel IN ('Solid fossil fuels', 'Natural gas', 'Oil', 'Nuclear', 'Renewables and biofuels', 'Non-renewable waste')
USING first(mtoe) ORDER BY year
