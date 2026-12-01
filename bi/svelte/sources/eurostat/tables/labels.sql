-- Names of the Eurostat codes used on the pages, one row per (dim, code), read from the
-- Eurostat code lists when the sources run. Partners (trade origin) are geo codes.
SELECT 'geo' AS dim, * FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/GEO/latest?format=TSV&lang=en', header = false, delim = '\t', quote = '', columns = {'code': 'VARCHAR', 'label': 'VARCHAR'})
UNION ALL
SELECT 'siec', * FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/SIEC/latest?format=TSV&lang=en', header = false, delim = '\t', quote = '', columns = {'code': 'VARCHAR', 'label': 'VARCHAR'})
UNION ALL
SELECT 'nrg_bal', * FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/NRG_BAL/latest?format=TSV&lang=en', header = false, delim = '\t', quote = '', columns = {'code': 'VARCHAR', 'label': 'VARCHAR'})
UNION ALL
SELECT 'nrg_prc', * FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/NRG_PRC/latest?format=TSV&lang=en', header = false, delim = '\t', quote = '', columns = {'code': 'VARCHAR', 'label': 'VARCHAR'})
