-- Electricity prices for household consumers - bi-annual data (nrg_pc_204), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_204/default/table?lang=en
-- Fixed: siec E7000, nrg_cons KWH2500-4999, unit KWH. Columns: tax (2 codes), currency (2 codes), geo (all).
SELECT tax, currency, geo, TIME_PERIOD AS semester,
       make_date(left(TIME_PERIOD, 4)::INTEGER, IF(right(TIME_PERIOD, 2) = 'S2', 7, 1), 1) AS date,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_pc_204/S.E7000.KWH2500-4999.KWH.I_TAX+X_TAX.EUR+PPS.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
