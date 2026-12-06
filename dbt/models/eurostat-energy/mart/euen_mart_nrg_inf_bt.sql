-- Batteries power capacities and energy storage (nrg_inf_bt), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_bt/default/table?lang=en
-- Fixed: plant_tec CAP_BAP, siec BA100, unit MW. Columns: geo (all).
SELECT geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_inf_bt') }}
WHERE value IS NOT NULL
