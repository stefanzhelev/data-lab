-- Energy intensity (nrg_ind_ei), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ei/default/table?lang=en
-- Fixed: nrg_bal EI_GDP_PPS, unit KGOE_TEUR_PPS. Columns: geo (all).
SELECT geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_ei/A.EI_GDP_PPS.KGOE_TEUR_PPS.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
