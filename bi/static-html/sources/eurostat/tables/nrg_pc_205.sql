-- Electricity prices for non-household consumers - bi-annual data (nrg_pc_205), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_205/default/table?lang=en
-- Fixed: siec E7000, nrg_cons MWH500-1999, unit KWH, tax X_VAT, currency EUR. Columns: geo (all).
SELECT geo, TIME_PERIOD AS semester,
       make_date(left(TIME_PERIOD, 4)::INTEGER, IF(right(TIME_PERIOD, 2) = 'S2', 7, 1), 1) AS date,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_pc_205/S.E7000.MWH500-1999.KWH.X_VAT.EUR.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
