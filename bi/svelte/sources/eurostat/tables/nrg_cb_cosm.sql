-- Crude oil supply - monthly data (nrg_cb_cosm), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_cosm/default/table?lang=en
-- Fixed: nrg_bal IMP. Columns: indic_nrg (2 codes), geo (all).
SELECT indic_nrg, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_cosm/M.IMP.VOL_THS_BBL+AVGPRC_USD_BBL.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
