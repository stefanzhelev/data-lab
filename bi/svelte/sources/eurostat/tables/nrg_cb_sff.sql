-- Solid fossil fuels supply, transformation and consumption - annual data (nrg_cb_sff), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_sff/default/table?lang=en
-- Fixed: unit THS_T. Columns: nrg_bal (3 codes), siec (2 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_sff/A.IPRD+IMP+IC_CAL.C0100+C0200.THS_T.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
