-- Households energy consumption - quantities (nrg_d_hhq), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_d_hhq/default/table?lang=en
-- Fixed: unit TJ. Columns: nrg_bal (7 codes), siec (8 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_d_hhq') }}
WHERE value IS NOT NULL
