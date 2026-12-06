-- Electricity production capacities (nrg_inf_epc), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_epc/default/table?lang=en
-- Fixed: plant_tec CAP_NET_ELC, operator TOTAL, unit MW. Columns: siec (9 codes), geo (all).
SELECT siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_inf_epc') }}
WHERE value IS NOT NULL
