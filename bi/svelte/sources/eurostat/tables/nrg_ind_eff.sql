-- Primary and final energy consumption (nrg_ind_eff), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_eff/default/table?lang=en
-- Fixed: unit MTOE. Columns: nrg_bal (4 codes), geo (all).
SELECT nrg_bal, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_eff/A.PEC_EED+FEC_EED+PEC_DT2030+FEC_DT2030.MTOE.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
