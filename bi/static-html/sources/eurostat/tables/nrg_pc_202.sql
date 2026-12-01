-- Gas prices for household consumers - bi-annual data (nrg_pc_202), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_202/default/table?lang=en
-- Fixed: siec G3000, nrg_cons GJ20-199, unit KWH. Columns: tax (2 codes), currency (2 codes), geo (all).
SELECT tax, currency, geo, TIME_PERIOD AS semester,
       make_date(left(TIME_PERIOD, 4)::INTEGER, IF(right(TIME_PERIOD, 2) = 'S2', 7, 1), 1) AS date,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_pc_202/S.G3000.GJ20-199.KWH.I_TAX+X_TAX.EUR+PPS.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
