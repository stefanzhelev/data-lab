-- Cooling and heating degree days by country - annual data (nrg_chdd_a), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_chdd_a/default/table?lang=en
-- Fixed: nothing. Columns: unit (all), indic_nrg (all), geo (all).
SELECT unit, indic_nrg, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_chdd_a/A...?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
