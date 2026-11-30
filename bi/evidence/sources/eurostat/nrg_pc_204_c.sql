-- Electricity prices components for household consumers (nrg_pc_204_c), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_204_c/default/table?lang=en
-- Fixed: nrg_cons KWH2500-4999, currency EUR. Columns: nrg_prc (4 codes), geo (all).
SELECT nrg_prc, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_pc_204_c/A.KWH2500-4999.NRG_SUP+NETC+TAX_FEE_LEV_CHRG+VAT.EUR.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
