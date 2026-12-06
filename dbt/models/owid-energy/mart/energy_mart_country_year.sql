-- One row per country (plus World) and year from 1985, with its continent: the electricity
-- transition page's table (bi/static-html/sources/energy/). Regions and aggregates (no ISO code, or
-- an OWID_ one) are left out, except World; so is Antarctica.
select
    e.country,
    e.iso_code,
    coalesce(c.region, case when e.country = 'World' then 'World' end) as region,
    e.year,
    e.population,
    e.gdp,
    e.primary_energy_consumption,
    e.energy_per_capita,
    e.electricity_generation,
    e.coal_electricity,
    e.gas_electricity,
    e.oil_electricity,
    e.nuclear_electricity,
    e.hydro_electricity,
    e.wind_electricity,
    e.solar_electricity,
    e.other_renewable_electricity,
    e.low_carbon_share_elec,
    e.carbon_intensity_elec
from {{ ref('energy_src_energy_data') }} as e
left join {{ ref('energy_src_continents') }} as c on c.iso_code = e.iso_code
where e.year >= 1985
    and e.country <> 'Antarctica'
    and (e.iso_code is not null and not starts_with(e.iso_code, 'OWID_') or e.country = 'World')
order by e.country, e.year
