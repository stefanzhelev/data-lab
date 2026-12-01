-- Batteries power capacities and energy storage (nrg_inf_bt), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_bt/default/table?lang=en
-- Fixed: plant_tec CAP_BAP, siec BA100, unit MW. Columns: geo (all).
SELECT geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_inf_bt/A.CAP_BAP.BA100.MW.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
