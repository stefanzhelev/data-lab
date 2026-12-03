-- The glossary: one row per indicator, keyed by its column in the CSV (the glossary writes
-- "account.t.d" for the column account_t_d), with its name and definition. Names end in the
-- population they are a share of, "(%, age 15+)", dropped here since every one is the same.
select
    replace(trim("Series"), '.', '_') as indicator,
    trim("Series") as findex_code,
    trim(regexp_replace("Indicator name", '\s*\(%[^)]*\)\s*$', '')) as name,
    trim("Definition") as definition
from {{ source('findex_raw', 'glossary') }}
where "Series" is not null
