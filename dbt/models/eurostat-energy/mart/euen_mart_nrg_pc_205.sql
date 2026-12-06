-- Electricity prices for non-household consumers - bi-annual data (nrg_pc_205), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_205/default/table?lang=en
-- Fixed: siec E7000, nrg_cons MWH500-1999, unit KWH, tax X_VAT, currency EUR. Columns: geo (all).
SELECT geo, TIME_PERIOD AS semester,
       make_date(left(TIME_PERIOD, 4)::INTEGER, IF(right(TIME_PERIOD, 2) = 'S2', 7, 1), 1) AS date,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_pc_205') }}
WHERE value IS NOT NULL
