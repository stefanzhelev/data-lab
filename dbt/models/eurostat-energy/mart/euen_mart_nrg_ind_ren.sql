-- Renewable energy share (nrg_ind_ren), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ren/default/table?lang=en
-- Fixed: nothing. Columns: nrg_bal (4 codes), unit (all), geo (all).
SELECT nrg_bal, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_ren') }}
WHERE value IS NOT NULL
