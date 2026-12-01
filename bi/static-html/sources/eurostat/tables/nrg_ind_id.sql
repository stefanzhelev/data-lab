-- Energy imports dependency (nrg_ind_id), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_id/default/table?lang=en
-- Fixed: nothing. Columns: siec (4 codes), unit (all), geo (all).
SELECT siec, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_ind_id/A.TOTAL+C0000X0350-0370+G3000+O4000XBIO..?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
