-- Oil and petroleum products supply, transformation and consumption - monthly data (nrg_cb_oilm), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_oilm/default/table?lang=en
-- Fixed: nrg_bal GID_OBS, unit THS_T. Columns: siec (5 codes), geo (all).
SELECT siec, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_oilm/M.GID_OBS.O4652+O4671+O4661+O4630+O4680.THS_T.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
