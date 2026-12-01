-- Natural gas imports - annual data (nrg_ti_gas), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ti_gas/default/table?lang=en
-- Fixed: siec G3000, unit TJ_GCV, geo EU27_2020. Columns: partner (all).
SELECT partner, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ti_gas/A.G3000..TJ_GCV.EU27_2020?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
