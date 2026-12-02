-- AI chip types, as published in Epoch's chip sales dataset: specs and H100 equivalents per chip
-- (8-bit OP/s relative to an H100).
select
    "Name" as chip_type,
    "Designer" as designer,
    "Primarily for Chinese market"::boolean as primarily_for_china,
    "Release date"::date as release_date,
    "TDP (W) (from ML Hardware (linked))"::double as tdp_w,
    "Unofficial estimated TDP (W)"::double as tdp_estimated_w,
    "16-bit FLOP/s"::double as flops_16bit,
    "8-bit OP/s"::double as ops_8bit,
    "Memory"::double as memory_bytes,
    "Memory bandwidth"::double as memory_bandwidth_bytes_s,
    "H100e"::double as h100e_per_chip,
    "Cost per chip (approx.)"::double as cost_per_chip_usd
from {{ source('aidc_raw', 'chip_types') }}
