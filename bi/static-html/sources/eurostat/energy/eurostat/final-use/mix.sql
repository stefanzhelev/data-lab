-- split: country, sector
-- Fuel mix of final energy consumption, %, for every country (and the EU) and sector.
PIVOT (SELECT country, sector, year, fuel, round(share, 1) AS share FROM fecf WHERE sector IS NOT NULL AND fuel IS NOT NULL)
ON fuel IN ('Solid fossil fuels', 'Natural gas', 'Oil', 'Renewables and biofuels', 'Electricity', 'Heat', 'Other')
USING first(share) ORDER BY country, sector, year
