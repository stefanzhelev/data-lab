-- Renewables and wastes' electricity production capacities (nrg_inf_epcrw), read from the Eurostat API when the sources run.
-- https://ec.europa.eu/eurostat/databrowser/view/nrg_inf_epcrw/default/table?lang=en
-- Fixed: plant_tec CAP_NET_ELC, unit MW. Columns: siec (8 codes), geo (all).
SELECT siec, geo, TIME_PERIOD::INTEGER AS year,
       TRY_CAST(OBS_VALUE AS DOUBLE) AS value, OBS_FLAG AS flag
FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/nrg_inf_epcrw/A.RA100+RA200+RA310+RA320+RA420+R5100+R5300+W6000.CAP_NET_ELC.MW.?format=SDMX-CSV&compressed=false', all_varchar = true)
WHERE value IS NOT NULL
