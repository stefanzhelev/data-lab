-- Hydrogen, ammonia and e-fuels production (nrg_ind_psth2), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_psth2/default/table?lang=en
-- Fixed: siec HYD, unit TJ. Columns: nrg_tech (8 codes), geo (all).
SELECT nrg_tech, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_psth2/A.NG+OIL_PP+SF+REN+NRW+ELC_ELCYS+ELC_OTH+OTH.HYD.TJ.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
