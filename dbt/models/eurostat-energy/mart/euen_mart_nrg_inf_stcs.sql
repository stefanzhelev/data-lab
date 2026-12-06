-- Solar thermal collectors' surface (nrg_inf_stcs), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_stcs/default/table?lang=en
-- Fixed: nothing. Columns: plant_tec (all), unit (all), geo (all).
SELECT plant_tec, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_inf_stcs') }}
WHERE value IS NOT NULL
