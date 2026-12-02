-- Chips of one type at one site from a date on, as published. A count holds until the next row for the
-- same site and chip type. Sources are lower-cased: the file spells "Company disclosure" two ways.
select
    "Handle" as handle,
    "Data center" as data_center,
    "Date"::date as event_date,
    "Chip type" as chip_type,
    "Number of Units"::bigint as units,
    lower("Chip type source") as chip_type_source,
    lower("Number of Units source") as units_source,
    {{ aidc_untagged('"Owner"') }} as owner,
    {{ aidc_tag('"Owner"') }} as owner_confidence,
    "User" as users_tagged,
    "Notes" as notes
from {{ source('aidc_raw', 'data_center_chip_quantities') }}
