-- Crude oil supply - monthly data (nrg_cb_cosm), from the raw cache (dbt/scripts/euen_cache_raw.py).
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_cosm/default/table?lang=en
-- Fixed: nrg_bal IMP. Columns: indic_nrg (2 codes), geo (all).
SELECT indic_nrg, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM {{ source('euen_raw', 'nrg_cb_cosm') }}
WHERE value IS NOT NULL
