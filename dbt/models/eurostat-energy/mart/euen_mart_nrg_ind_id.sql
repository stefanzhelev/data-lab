-- Energy imports dependency (nrg_ind_id), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_id/default/table?lang=en
-- Fixed: nothing. Columns: siec (4 codes), unit (all), geo (all).
SELECT siec, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_id') }}
WHERE value IS NOT NULL
