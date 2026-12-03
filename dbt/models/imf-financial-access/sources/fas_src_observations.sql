-- FAS as published, typed, one row per country, series and year, with the IMF's series name. The
-- metadata the API repeats on every row (publisher, contact, licence...) is left out. value is null
-- where the IMF lists a series or year without publishing a value (about 45% of the rows).
select
    "COUNTRY" as country,
    "INDICATOR" as indicator,
    "SECTOR" as sector,
    "COUNTERPARTY_SECTOR" as counterparty_sector,
    "SEX" as sex,
    "TYPE_OF_TRANSFORMATION" as transformation,
    "UNIT" as unit,
    try_cast("SCALE" as integer) as scale,
    try_cast("TIME_PERIOD" as integer) as year,
    try_cast("OBS_VALUE" as double) as value,
    "SERIES_NAME" as series_name,
    try_cast("UPDATE_DATE" as timestamptz) as updated_at
from {{ source('fas_raw', 'fas') }}
