-- Simplified energy balances (nrg_bal_s), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_bal_s/default/table?lang=en
-- Fixed: unit KTOE. Columns: nrg_bal (10 codes), siec (11 codes), geo (all).
SELECT nrg_bal, siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_bal_s/A.PPRD+IMP+EXP+GAE+FC_E+FC_IND_E+FC_TRA_E+FC_OTH_HH_E+FC_OTH_CP_E+FC_OTH_AF_E.TOTAL+C0000X0350-0370+P1000+S2000+G3000+O4000XBIO+RA000+N900H+E7000+H8000+W6100_6220.KTOE.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
