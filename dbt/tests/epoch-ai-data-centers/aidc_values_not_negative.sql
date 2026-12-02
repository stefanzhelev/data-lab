select *
from {{ ref('aidc_src_timelines') }}
where it_power_mw < 0 or facility_power_mw < 0 or h100e < 0 or capex_total_busd < 0
