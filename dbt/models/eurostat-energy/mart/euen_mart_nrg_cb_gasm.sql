-- Gas supply, transformation and consumption - monthly data (nrg_cb_gasm), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_gasm/default/table?lang=en
-- Fixed: siec G3000, unit TJ_GCV. Columns: nrg_bal (3 codes), geo (all).
SELECT nrg_bal, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_gasm') }}
WHERE value IS NOT NULL
