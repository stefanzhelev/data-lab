-- Share of fuels in final energy consumption (nrg_ind_fecf), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_fecf/default/table?lang=en
-- Fixed: nothing. Columns: nrg_bal (all), siec (all), unit (all), geo (all).
SELECT nrg_bal, siec, unit, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_fecf') }}
WHERE value IS NOT NULL
