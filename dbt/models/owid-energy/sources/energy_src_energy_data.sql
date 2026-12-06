-- OWID's energy dataset as published, the columns the marts use, typed. Countries and regions alike
-- (regions have no ISO code or an OWID_ one).
select
    country,
    nullif(iso_code, '') as iso_code,
    year::integer as year,
    try_cast(population as double) as population,
    try_cast(gdp as double) as gdp,
    try_cast(primary_energy_consumption as double) as primary_energy_consumption,
    try_cast(energy_per_capita as double) as energy_per_capita,
    try_cast(electricity_generation as double) as electricity_generation,
    try_cast(coal_electricity as double) as coal_electricity,
    try_cast(gas_electricity as double) as gas_electricity,
    try_cast(oil_electricity as double) as oil_electricity,
    try_cast(nuclear_electricity as double) as nuclear_electricity,
    try_cast(hydro_electricity as double) as hydro_electricity,
    try_cast(wind_electricity as double) as wind_electricity,
    try_cast(solar_electricity as double) as solar_electricity,
    try_cast(other_renewable_electricity as double) as other_renewable_electricity,
    try_cast(low_carbon_share_elec as double) as low_carbon_share_elec,
    try_cast(carbon_intensity_elec as double) as carbon_intensity_elec
from {{ source('energy_raw', 'energy_data') }}
