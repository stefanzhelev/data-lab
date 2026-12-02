-- Chips of each type at each site at each month end, from the site's first row for that type on: the
-- count in force then. H100e is units x the chip type's H100e per chip.
with series as (
    select data_center, chip_type, min(event_date) as first_date
    from {{ ref('aidc_src_chip_quantities') }}
    group by all
),

grid as (
    select s.data_center, s.chip_type, m.month_end, m.is_planned
    from series as s
    inner join {{ ref('aidc_calc_months') }} as m
        on m.month_end >= s.first_date
)

select
    g.data_center,
    g.chip_type,
    g.month_end,
    g.is_planned,
    q.units,
    q.units * c.h100e_per_chip as h100e,
    q.units_source
from grid as g
asof inner join {{ ref('aidc_src_chip_quantities') }} as q
    on g.data_center = q.data_center
    and g.chip_type = q.chip_type
    and g.month_end >= q.event_date
left join {{ ref('aidc_src_chip_types') }} as c
    on g.chip_type = c.chip_type
