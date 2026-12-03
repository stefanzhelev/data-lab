-- Both enterprise datasets as one table, one row per country, year, indicator, unit, size class and
-- sector, withheld (null) values left out. The two overlap on all sectors x 10+ employees (C10-S951_X_K
-- x GE10) with the same values; the row from isoc_eb_ai is kept.
with combined as (
    select * from {{ ref('euai_src_enterprises_by_size') }}
    union all
    select * from {{ ref('euai_src_enterprises_by_sector') }}
)

select
    geo,
    year,
    indic_is,
    unit,
    size_emp,
    nace_r2,
    value,
    obs_flag,
    dataset
from combined
where value is not null
qualify row_number() over (
    partition by geo, year, indic_is, unit, size_emp, nace_r2
    order by dataset = 'isoc_eb_ai' desc
) = 1
