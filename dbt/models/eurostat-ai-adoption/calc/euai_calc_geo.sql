-- The countries and aggregates in the data, with their names and what they are: the EU (EU27_2020),
-- the euro area, an EU member state, or another European country Eurostat surveys (EFTA members,
-- candidate countries). The EU's 27 members are listed here: the code list doesn't say.
with codes as (
    select distinct geo from {{ ref('euai_src_enterprises_by_size') }}
    union
    select distinct geo from {{ ref('euai_src_individuals') }}
),

eu27 as (
    select unnest([
        'AT', 'BE', 'BG', 'CY', 'CZ', 'DE', 'DK', 'EE', 'EL', 'ES', 'FI', 'FR', 'HR', 'HU',
        'IE', 'IT', 'LT', 'LU', 'LV', 'MT', 'NL', 'PL', 'PT', 'RO', 'SE', 'SI', 'SK'
    ]) as geo
)

select
    c.geo,
    case c.geo
        when 'EU27_2020' then 'European Union'
        -- the code list names these two with their membership history, e.g. "Euro area – 20 countries (from 2023)"
        when 'EA' then 'Euro area'
        else l.label
    end as geo_name,
    case
        when c.geo = 'EU27_2020' then 'eu'
        when c.geo like 'EA%' then 'euro_area'
        when c.geo in (select geo from eu27) then 'eu_member'
        else 'other_country'
    end as geo_type
from codes as c
left join {{ ref('euai_src_codelists') }} as l
    on l.dimension = 'geo' and l.code = c.geo
