-- Solid fossil fuels supply, transformation and consumption - monthly data (nrg_cb_sffm), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_sffm/default/table?lang=en
-- Fixed: nrg_bal GID_OBS, unit THS_T. Columns: siec (2 codes), geo (all).
SELECT siec, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_sffm/M.GID_OBS.C0100+C0200.THS_T.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
