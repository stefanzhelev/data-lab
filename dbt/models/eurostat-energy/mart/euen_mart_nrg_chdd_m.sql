-- Cooling and heating degree days by country - monthly data (nrg_chdd_m), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_chdd_m/default/table?lang=en
-- Fixed: nothing. Columns: unit (all), indic_nrg (all), geo (all).
SELECT unit, indic_nrg, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_chdd_m') }}
WHERE value IS NOT NULL
