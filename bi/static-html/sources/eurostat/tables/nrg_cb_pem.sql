-- Net electricity generation by type of fuel - monthly data (nrg_cb_pem), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_pem/default/table?lang=en
-- Fixed: unit GWH. Columns: siec (12 codes), geo (all).
SELECT siec, geo, strptime(TIME_PERIOD, '%Y-%m')::DATE AS month,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_pem/M.TOTAL+C0000+G3000+O4000XBIO+N9000+RA100+RA200+RA300+RA400+CF_R+CF_NR_OTH+X9900.GWH.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
