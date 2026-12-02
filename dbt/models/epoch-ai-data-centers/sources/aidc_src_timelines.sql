-- One row per site and dated observation (or announced plan), as published. IT power covers servers,
-- network and storage; facility power adds cooling and other overhead. Costs in 2025 USD billions.
select
    "Data center" as data_center,
    "Date"::date as event_date,
    "Construction status" as construction_status,
    "Buildings operational"::double as buildings_operational,
    "IT power (MW)"::double as it_power_mw,
    "Power (MW)"::double as facility_power_mw,
    "H100 equivalents"::double as h100e,
    "Performance (8-bit OP/s)"::double as performance_8bit_ops,
    "Total capital cost (2025 USD billions)"::double as capex_total_busd,
    "Compute cost (2025 USD billions)"::double as capex_compute_busd,
    "Construction cost (2025 USD billions)"::double as capex_construction_busd,
    "Annual operating cost (2025 USD billions)"::double as opex_annual_busd,
    "Water use (MGD)"::double as water_use_mgd
from {{ source('aidc_raw', 'data_center_timelines') }}
