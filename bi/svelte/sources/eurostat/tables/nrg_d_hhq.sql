-- Households energy consumption - quantities (nrg_d_hhq), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_d_hhq/default/table?lang=en
-- Fixed: unit TJ. Columns: nrg_bal (7 codes), siec (8 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_d_hhq/A.FC_OTH_HH_E+FC_OTH_HH_E_SH+FC_OTH_HH_E_SC+FC_OTH_HH_E_WH+FC_OTH_HH_E_CK+FC_OTH_HH_E_LE+FC_OTH_HH_E_OE.TOTAL+SFF_P1000_S2000+G3000+O4000+RA000+RA600+E7000+H8000.TJ.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
