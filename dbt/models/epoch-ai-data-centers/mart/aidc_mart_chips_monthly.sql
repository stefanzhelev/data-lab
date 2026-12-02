-- Chips installed at each month end by chip type, across all sites: units and their H100 equivalents.
-- Covers the sites and dates Epoch has chip counts for, mostly estimated from IT power; units_disclosed
-- is the part a company disclosed.
select
    m.month_end,
    m.is_planned,
    m.chip_type,
    t.designer,
    count(distinct m.data_center) filter (where m.units > 0) as n_sites,
    sum(m.units)::bigint as units,
    (sum(m.units) filter (where m.units_source = 'company disclosure'))::bigint as units_disclosed,
    round(sum(m.h100e), 1) as h100e
from {{ ref('aidc_calc_chip_monthly') }} as m
left join {{ ref('aidc_src_chip_types') }} as t using (chip_type)
group by all
having sum(m.units) > 0
order by m.month_end, h100e desc
