-- Each site's figures at each month end from its first timeline row on: the row in force then.
with sites as (
    select data_center, min(event_date) as first_date
    from {{ ref('aidc_calc_timelines') }}
    group by data_center
),

grid as (
    select s.data_center, m.month_end, m.is_planned
    from sites as s
    inner join {{ ref('aidc_calc_months') }} as m
        on m.month_end >= s.first_date
)

select
    g.data_center,
    g.month_end,
    g.is_planned,
    t.event_date as as_of_event_date,
    t.it_power_mw,
    t.facility_power_mw,
    t.h100e,
    t.capex_total_busd,
    t.capex_compute_busd,
    t.opex_annual_busd
from grid as g
asof inner join {{ ref('aidc_calc_timelines') }} as t
    on g.data_center = t.data_center
    and g.month_end >= t.event_date
