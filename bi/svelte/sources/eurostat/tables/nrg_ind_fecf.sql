-- Share of fuels in final energy consumption (nrg_ind_fecf), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_fecf/default/table?lang=en
-- Fixed: nothing. Columns: nrg_bal (all), siec (all), unit (all), geo (all).
SELECT nrg_bal, siec, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_fecf/A....?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
