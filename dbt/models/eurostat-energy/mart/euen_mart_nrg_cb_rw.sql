-- Renewables and wastes supply, transformation and consumption (nrg_cb_rw), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_rw/default/table?lang=en
-- Fixed: nrg_bal IPRD, unit TJ. Columns: siec (7 codes), geo (all).
SELECT siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_rw') }}
WHERE value IS NOT NULL
