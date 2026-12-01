-- Renewable energy share (nrg_ind_ren), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ren/default/table?lang=en
-- Fixed: nothing. Columns: nrg_bal (4 codes), unit (all), geo (all).
SELECT nrg_bal, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_ren/A.REN+REN_TRA+REN_ELC+REN_HEAT_CL..?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
