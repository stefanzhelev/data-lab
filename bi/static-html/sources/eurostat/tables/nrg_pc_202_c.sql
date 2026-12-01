-- Gas prices components for household consumers (nrg_pc_202_c), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_pc_202_c/default/table?lang=en
-- Fixed: nrg_cons GJ20-199, currency EUR, unit KWH. Columns: nrg_prc (4 codes), geo (all).
SELECT nrg_prc, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_pc_202_c/A.NRG_SUP+NETC+TAX_FEE_LEV_CHRG+VAT.GJ20-199.EUR.KWH.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
