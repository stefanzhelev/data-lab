-- Cooling and heating degree days by country - annual data (nrg_chdd_a), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_chdd_a/default/table?lang=en
-- Fixed: nothing. Columns: unit (all), indic_nrg (all), geo (all).
SELECT unit, indic_nrg, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_chdd_a') }}
WHERE value IS NOT NULL
