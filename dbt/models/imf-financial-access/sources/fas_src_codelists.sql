-- The IMF's code lists, one row per list and code with its English label: the list is the file's
-- name (codelists/CL_COUNTRY.json -> CL_COUNTRY).
with lists as (
    select
        regexp_extract(filename, '(CL_[A-Z_]+)\.json$', 1) as codelist,
        unnest(data.codelists) as cl
    from {{ source('fas_raw', 'codelists') }}
)
select
    codelist,
    c.id as code,
    c.name as label
from lists, unnest(lists.cl.codes) as t(c)
