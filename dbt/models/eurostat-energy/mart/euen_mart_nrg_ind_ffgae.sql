-- Share of fossil fuels in gross available energy (nrg_ind_ffgae), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ffgae/default/table?lang=en
-- Fixed: nothing. Columns: unit (all), geo (all).
SELECT unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_ffgae') }}
WHERE value IS NOT NULL
