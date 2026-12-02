-- Capacity at each month end by country and chip owner: the long table behind the build-out charts.
-- Sum over country or owner for totals. is_planned marks month ends after the snapshot: from there on
-- the figures are announced or projected, and only for sites already in the dataset.
select
    s.month_end,
    s.is_planned,
    d.country,
    coalesce(d.owner, 'Undisclosed') as owner,
    count(*) filter (where s.it_power_mw > 0) as n_sites_powered,
    round(sum(s.it_power_mw), 3) as it_power_mw,
    round(sum(s.facility_power_mw), 3) as facility_power_mw,
    round(sum(s.h100e), 1) as h100e,
    round(sum(s.capex_total_busd), 4) as capex_busd,
    round(sum(s.opex_annual_busd), 4) as opex_annual_busd
from {{ ref('aidc_calc_site_monthly') }} as s
inner join {{ ref('aidc_src_data_centers') }} as d using (data_center)
group by all
order by s.month_end, d.country, owner
