-- Every dated row of every site's timeline, with the site's owner and country, for a per-site view.
select
    t.data_center,
    d.country,
    d.owner,
    t.event_date,
    t.valid_to,
    t.is_planned,
    t.is_current,
    t.construction_status,
    t.buildings_operational,
    round(t.it_power_mw, 3) as it_power_mw,
    round(t.facility_power_mw, 3) as facility_power_mw,
    round(t.h100e, 1) as h100e,
    round(t.capex_total_busd, 4) as capex_busd,
    round(t.capex_compute_busd, 4) as capex_compute_busd,
    round(t.capex_construction_busd, 4) as capex_construction_busd,
    round(t.opex_annual_busd, 4) as opex_annual_busd,
    t.water_use_mgd
from {{ ref('aidc_calc_timelines') }} as t
inner join {{ ref('aidc_src_data_centers') }} as d using (data_center)
order by t.data_center, t.event_date
