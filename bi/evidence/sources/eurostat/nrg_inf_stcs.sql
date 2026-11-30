-- Solar thermal collectors' surface (nrg_inf_stcs), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_stcs/default/table?lang=en
-- Fixed: nothing. Columns: plant_tec (all), unit (all), geo (all).
SELECT plant_tec, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_inf_stcs/A...?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
