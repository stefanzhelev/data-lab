-- One row per site, as published, with snake_case names. Owner and project are split from their
-- confidence tag; users stay one tagged list (aidc_calc_site_users has one row per user). Epoch's own
-- "current" figures are kept (epoch_current_*) to check ours against.
select
    "Name" as data_center,
    "Country" as country,
    "Address" as address,
    {{ aidc_untagged('"Owner"') }} as owner,
    {{ aidc_tag('"Owner"') }} as owner_confidence,
    "Users" as users_tagged,
    {{ aidc_untagged('"Project"') }} as project,
    {{ aidc_tag('"Project"') }} as project_confidence,
    "Investors" as investors,
    "Construction companies" as construction_companies,
    "Energy companies" as energy_companies,
    "Current chip types" as current_chip_types,
    "All chip types" as all_chip_types,
    "Current power (MW)"::double as epoch_current_it_power_mw,
    "Current H100 equivalents"::double as epoch_current_h100e,
    "Current total capital cost (2025 USD billions)"::double as epoch_current_capex_busd,
    "Calculations sheet" as calculations_sheet_url,
    "Selected Sources" as selected_sources
from {{ source('aidc_raw', 'data_centers') }}
