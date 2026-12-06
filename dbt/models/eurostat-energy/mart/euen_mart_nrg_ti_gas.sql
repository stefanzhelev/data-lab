-- Natural gas imports - annual data (nrg_ti_gas), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ti_gas/default/table?lang=en
-- Fixed: siec G3000, unit TJ_GCV, geo EU27_2020. Columns: partner (all).
SELECT partner, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ti_gas') }}
WHERE value IS NOT NULL
