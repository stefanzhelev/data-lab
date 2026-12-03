-- isoc_eb_ai as published: one row per country, year, indicator, unit and size class, for all
-- sectors together (nace_r2 C10-S951_X_K). Values are percentages; null where Eurostat withholds them
-- (conf_status C, confidential).
select
    {{ euai_sdmx_columns() }},
    size_emp,
    nace_r2
from {{ source('euai_raw', 'isoc_eb_ai') }}
