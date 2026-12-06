-- Renewables and wastes' electricity production capacities (nrg_inf_epcrw), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_epcrw/default/table?lang=en
-- Fixed: plant_tec CAP_NET_ELC, unit MW. Columns: siec (8 codes), geo (all).
SELECT siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_inf_epcrw') }}
WHERE value IS NOT NULL
