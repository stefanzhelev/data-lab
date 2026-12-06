-- Emergency oil stocks in days equivalent - monthly data (nrg_stk_oem), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_stk_oem/default/table?lang=en
-- Fixed: stk_flow STK_EUE_DIR, unit NR. Columns: geo (all).
SELECT geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_stk_oem') }}
WHERE value IS NOT NULL
