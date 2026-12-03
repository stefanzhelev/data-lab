-- isoc_eb_ain2 as published: one row per country, year, indicator, unit and NACE Rev. 2 sector (or
-- group of sectors), for enterprises with 10+ persons employed (size_emp GE10).
select
    {{ euai_sdmx_columns() }},
    size_emp,
    nace_r2
from {{ source('euai_raw', 'isoc_eb_ain2') }}
