-- Renewables and wastes supply, transformation and consumption (nrg_cb_rw), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_cb_rw/default/table?lang=en
-- Fixed: nrg_bal IPRD, unit TJ. Columns: siec (7 codes), geo (all).
SELECT siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_cb_rw/A.IPRD.R5110-5150_W6000RI+R5200+R5300+RA600+RA410+RA200+W6210.TJ.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
