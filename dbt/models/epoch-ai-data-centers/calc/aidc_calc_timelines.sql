-- Each site's timeline as steps: a row's figures hold from event_date until the next row (valid_to,
-- exclusive; null on the last row). is_planned marks rows after the snapshot date (announced or
-- projected, not yet seen); is_current marks the row in force on the snapshot date, the one Epoch's
-- "current" figures come from. Missing H100e or capex at a construction-only row is 0, as at the
-- rows around it.
select
    data_center,
    event_date,
    lead(event_date) over (partition by data_center order by event_date) as valid_to,
    event_date > date '{{ var("aidc_snapshot") }}' as is_planned,
    coalesce(
        event_date = max(event_date) filter (where event_date <= date '{{ var("aidc_snapshot") }}')
            over (partition by data_center),
        false
    ) as is_current,
    construction_status,
    buildings_operational,
    it_power_mw,
    facility_power_mw,
    coalesce(h100e, 0) as h100e,
    performance_8bit_ops,
    capex_total_busd,
    capex_compute_busd,
    capex_construction_busd,
    opex_annual_busd,
    water_use_mgd
from {{ ref('aidc_src_timelines') }}
