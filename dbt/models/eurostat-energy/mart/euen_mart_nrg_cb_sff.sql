-- Solid fossil fuels supply, transformation and consumption - annual data (nrg_cb_sff), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_sff/default/table?lang=en
-- Fixed: unit THS_T. Columns: nrg_bal (3 codes), siec (2 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_sff') }}
WHERE value IS NOT NULL
