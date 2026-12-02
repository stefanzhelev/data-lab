select
    iso_alpha_2::varchar as iso_alpha_2,
    iso_alpha_3,
    country_name
from {{ source('aei_raw', 'iso_country_codes') }}
