-- Oil and petroleum products import dependency by country of origin (nrg_ind_idooil), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_idooil/default/table?lang=en
-- Fixed: nothing. Columns: siec (all), partner (all), unit (all), geo (all).
SELECT siec, partner, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_idooil') }}
WHERE value IS NOT NULL
