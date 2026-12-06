-- Names of the Eurostat codes used on the pages, one row per (dim, code), read from the
-- Eurostat code lists in the raw cache. Partners (trade origin) are geo codes.
SELECT 'geo' AS dim, * FROM {{ source('euen_raw', 'codelist_geo') }}
UNION ALL
SELECT 'siec', * FROM {{ source('euen_raw', 'codelist_siec') }}
UNION ALL
SELECT 'nrg_bal', * FROM {{ source('euen_raw', 'codelist_nrg_bal') }}
UNION ALL
SELECT 'nrg_prc', * FROM {{ source('euen_raw', 'codelist_nrg_prc') }}
