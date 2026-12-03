-- isoc_ai_iaiu as published: one row per country, year, indicator, unit and group of individuals
-- (ind_type: all individuals, by age, sex, education, employment...).
select
    {{ euai_sdmx_columns() }},
    ind_type
from {{ source('euai_raw', 'isoc_ai_iaiu') }}
