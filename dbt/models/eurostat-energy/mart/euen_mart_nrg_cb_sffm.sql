-- Solid fossil fuels supply, transformation and consumption - monthly data (nrg_cb_sffm), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_sffm/default/table?lang=en
-- Fixed: nrg_bal GID_OBS, unit THS_T. Columns: siec (2 codes), geo (all).
SELECT siec, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_sffm') }}
WHERE value IS NOT NULL
