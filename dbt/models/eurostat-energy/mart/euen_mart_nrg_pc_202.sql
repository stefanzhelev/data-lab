-- Gas prices for household consumers - bi-annual data (nrg_pc_202), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_202/default/table?lang=en
-- Fixed: siec G3000, nrg_cons GJ20-199, unit KWH. Columns: tax (2 codes), currency (2 codes), geo (all).
SELECT tax, currency, geo, TIME_PERIOD AS semester,
       make_date(left(TIME_PERIOD, 4)::INTEGER, IF(right(TIME_PERIOD, 2) = 'S2', 7, 1), 1) AS date,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_pc_202') }}
WHERE value IS NOT NULL
