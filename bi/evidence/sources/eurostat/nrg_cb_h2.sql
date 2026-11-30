-- Hydrogen, ammonia and e-fuels supply, transformation and consumption (nrg_cb_h2), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_h2/default/table?lang=en
-- Fixed: unit TJ. Columns: nrg_bal (8 codes), siec (2 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_h2/A.IPRD+IMP+EXP+IC_OBS+TI_RPI_RI+TI_AMMP+FC_NE+FC_E.HYD+AMM.TJ.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
