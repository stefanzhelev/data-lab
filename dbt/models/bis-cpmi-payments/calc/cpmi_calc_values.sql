-- The comparative tables' values, one row per economy, series and year: as published
-- (value_published, in units of 10^unit_mult) and in plain units (value: USD, a number of payments,
-- cards or terminals, persons). Ratios (per inhabitant, % of GDP, shares, growth) have unit_mult 0
-- and are the same in both.
select
    v.country,
    concat_ws('.', v.indicator, v.measure, v.unit, v.instrument, v.withdrawal, v.terminal, v.card) as series_key,
    v.year,
    v.value as value_published,
    v.unit_mult,
    v.value * pow(10, v.unit_mult) as value
from {{ ref('cpmi_src_comparative') }} as v
