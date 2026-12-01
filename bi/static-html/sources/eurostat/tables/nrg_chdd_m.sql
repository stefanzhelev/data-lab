-- Cooling and heating degree days by country - monthly data (nrg_chdd_m), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_chdd_m/default/table?lang=en
-- Fixed: nothing. Columns: unit (all), indic_nrg (all), geo (all).
SELECT unit, indic_nrg, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_chdd_m/M...?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
