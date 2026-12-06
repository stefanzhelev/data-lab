-- OWID's continent of each country, by ISO3 code, as published.
select
    code as iso_code,
    entity as country,
    owid_region as region
from {{ source('energy_raw', 'continents') }}
where code is not null
