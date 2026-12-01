-- Electricity production capacities (nrg_inf_epc), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_epc/default/table?lang=en
-- Fixed: plant_tec CAP_NET_ELC, operator TOTAL, unit MW. Columns: siec (9 codes), geo (all).
SELECT siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_inf_epc/A.TOTAL+C0000+G3000+O4000+N9000+RA100+RA300+RA420+R5000_W6000.CAP_NET_ELC.TOTAL.MW.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
