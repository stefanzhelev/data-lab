-- Hydrogen, ammonia and e-fuels production (nrg_ind_psth2), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_psth2/default/table?lang=en
-- Fixed: siec HYD, unit TJ. Columns: nrg_tech (8 codes), geo (all).
SELECT nrg_tech, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_psth2') }}
WHERE value IS NOT NULL
