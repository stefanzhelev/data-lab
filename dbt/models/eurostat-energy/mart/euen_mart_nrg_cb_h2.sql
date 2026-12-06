-- Hydrogen, ammonia and e-fuels supply, transformation and consumption (nrg_cb_h2), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_h2/default/table?lang=en
-- Fixed: unit TJ. Columns: nrg_bal (8 codes), siec (2 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_h2') }}
WHERE value IS NOT NULL
