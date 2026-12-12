-- Reads three models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'aidc_mart_capacity_monthly'}}}) }}
-- At the last month end on or before the snapshot, the monthly totals must equal the sites' figures
-- in force then (no site lost or counted twice by the month grid or the country/owner grouping).
with month as (
    select max(month_end) as month_end
    from {{ ref('aidc_calc_months') }}
    where not is_planned
),

mart as (
    select sum(it_power_mw) as it_power_mw, sum(h100e) as h100e
    from {{ ref('aidc_mart_capacity_monthly') }}
    where month_end = (select month_end from month)
),

in_force as (
    select it_power_mw, h100e
    from {{ ref('aidc_calc_timelines') }}
    where event_date <= (select month_end from month)
    qualify event_date = max(event_date) over (partition by data_center)
),

sites as (
    select sum(it_power_mw) as it_power_mw, sum(h100e) as h100e
    from in_force
)

select *
from mart, sites
where abs(mart.it_power_mw - sites.it_power_mw) > 0.1
    or abs(mart.h100e - sites.h100e) > 10
