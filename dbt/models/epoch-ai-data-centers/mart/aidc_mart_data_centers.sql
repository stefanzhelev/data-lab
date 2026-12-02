-- One row per site: who owns and uses it, where it is, its figures on the snapshot date (current_*),
-- when it first had power, and the last figures in its timeline (planned_*, null when the timeline
-- ends before the snapshot). Rank and share are of current H100 equivalents across all sites.
-- snapshot_date (the same on every row) is the date the current figures are for.
with timelines as (
    select * from {{ ref('aidc_calc_timelines') }}
),

current_row as (
    select * from timelines where is_current
),

last_row as (
    select * from timelines
    qualify event_date = max(event_date) over (partition by data_center)
),

first_power as (
    select data_center, min(event_date) as first_operational_date
    from timelines
    where it_power_mw > 0 and not is_planned
    group by data_center
),

users as (
    select
        data_center,
        string_agg(user_name, ', ' order by user_name) as users,
        count(*) as n_users
    from {{ ref('aidc_calc_site_users') }}
    group by data_center
),

sites as (
    select
        d.data_center,
        d.country,
        d.address,
        d.owner,
        d.owner_confidence,
        u.users,
        u.n_users,
        d.project,
        d.project_confidence,
        d.current_chip_types,
        d.all_chip_types,
        f.first_operational_date,
        c.event_date as current_as_of,
        c.construction_status as current_status,
        coalesce(c.buildings_operational, 0) as current_buildings_operational,
        coalesce(c.it_power_mw, 0) as current_it_power_mw,
        coalesce(c.facility_power_mw, 0) as current_facility_power_mw,
        coalesce(c.h100e, 0) as current_h100e,
        coalesce(c.capex_total_busd, 0) as current_capex_busd,
        coalesce(c.opex_annual_busd, 0) as current_opex_annual_busd,
        c.water_use_mgd as current_water_use_mgd,
        case when l.is_planned then l.event_date end as planned_as_of,
        case when l.is_planned then l.it_power_mw end as planned_it_power_mw,
        case when l.is_planned then l.h100e end as planned_h100e,
        case when l.is_planned then l.capex_total_busd end as planned_capex_busd,
        d.calculations_sheet_url,
        date '{{ var("aidc_snapshot") }}' as snapshot_date
    from {{ ref('aidc_src_data_centers') }} as d
    left join current_row as c using (data_center)
    left join last_row as l using (data_center)
    left join first_power as f using (data_center)
    left join users as u using (data_center)
)

select
    rank() over (order by current_h100e desc) as h100e_rank,
    *,
    round(100 * current_h100e / sum(current_h100e) over (), 3) as h100e_share_pct
from sites
order by h100e_rank, data_center
