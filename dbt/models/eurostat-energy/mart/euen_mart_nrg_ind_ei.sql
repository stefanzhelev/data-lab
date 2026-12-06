-- Energy intensity (nrg_ind_ei), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_ind_ei/default/table?lang=en
-- Fixed: nrg_bal EI_GDP_PPS, unit KGOE_TEUR_PPS. Columns: geo (all).
SELECT geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_ind_ei') }}
WHERE value IS NOT NULL
