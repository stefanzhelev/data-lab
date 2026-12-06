-- Electricity prices components for household consumers (nrg_pc_204_c), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_204_c/default/table?lang=en
-- Fixed: nrg_cons KWH2500-4999, currency EUR. Columns: nrg_prc (4 codes), geo (all).
SELECT nrg_prc, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_pc_204_c') }}
WHERE value IS NOT NULL
