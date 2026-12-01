-- Share of fossil fuels in gross available energy (nrg_ind_ffgae), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ffgae/default/table?lang=en
-- Fixed: nothing. Columns: unit (all), geo (all).
SELECT unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_ffgae/A..?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
