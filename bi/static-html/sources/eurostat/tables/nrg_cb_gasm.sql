-- Gas supply, transformation and consumption - monthly data (nrg_cb_gasm), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_gasm/default/table?lang=en
-- Fixed: siec G3000, unit TJ_GCV. Columns: nrg_bal (3 codes), geo (all).
SELECT nrg_bal, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_gasm/M.IPRD+IMP+IC_OBS.G3000.TJ_GCV.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
