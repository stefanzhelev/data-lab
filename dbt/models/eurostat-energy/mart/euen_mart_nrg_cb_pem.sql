-- Net electricity generation by type of fuel - monthly data (nrg_cb_pem), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_pem/default/table?lang=en
-- Fixed: unit GWH. Columns: siec (12 codes), geo (all).
SELECT siec, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_pem') }}
WHERE value IS NOT NULL
