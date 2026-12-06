-- Oil and petroleum products supply, transformation and consumption - monthly data (nrg_cb_oilm), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_oilm/default/table?lang=en
-- Fixed: nrg_bal GID_OBS, unit THS_T. Columns: siec (5 codes), geo (all).
SELECT siec, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_oilm') }}
WHERE value IS NOT NULL
