-- Chart 1: world electricity by source (TWh), wide: one row per year, one column per source.
PIVOT (
    SELECT year, source, round(twh) AS twh FROM by_source WHERE country = 'World'
) ON source IN ('Coal', 'Gas', 'Oil', 'Nuclear', 'Hydro', 'Wind', 'Solar', 'Other renewables')
USING first(twh)
ORDER BY year
