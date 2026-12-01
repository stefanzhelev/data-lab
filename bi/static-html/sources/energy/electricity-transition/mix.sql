-- split: country
-- Chart 2: each country's mix (share of generation, %), one file per country for the dropdown.
-- Wide: one row per year, one column per source.
PIVOT (
    SELECT country, year, source, round(twh / electricity_generation * 100, 1) AS share
    FROM by_source
    WHERE country <> 'World' AND electricity_generation > 0
) ON source IN ('Coal', 'Gas', 'Oil', 'Nuclear', 'Hydro', 'Wind', 'Solar', 'Other renewables')
USING first(share)
ORDER BY country, year
