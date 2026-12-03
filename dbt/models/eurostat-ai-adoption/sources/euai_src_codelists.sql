-- Eurostat's code lists, one row per dimension and code: the dimension is the file's name
-- (codelists/INDIC_IS.tsv -> indic_is), lower-cased like the datasets' column names.
select
    lower(regexp_extract(filename, '([A-Z_0-9]+)\.tsv$', 1)) as dimension,
    code,
    label
from {{ source('euai_raw', 'codelists') }}
