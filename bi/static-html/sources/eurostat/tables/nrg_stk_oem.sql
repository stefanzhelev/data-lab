-- Emergency oil stocks in days equivalent - monthly data (nrg_stk_oem), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_stk_oem/default/table?lang=en
-- Fixed: stk_flow STK_EUE_DIR, unit NR. Columns: geo (all).
SELECT geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_stk_oem/M.STK_EUE_DIR.NR.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
