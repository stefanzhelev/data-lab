-- Primary and final energy consumption (nrg_ind_eff), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_eff/default/table?lang=en
-- Fixed: unit MTOE. Columns: nrg_bal (4 codes), geo (all).
SELECT nrg_bal, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_eff') }}
WHERE value IS NOT NULL
