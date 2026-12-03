-- At least 20 countries have cashless payments per inhabitant in the latest year: fewer means the BIS
-- published a year with few countries yet (or renamed the series cpmi_mart_countries picks), and the
-- page's rankings would quietly shrink.
with latest as (
    select max(year) as year from {{ ref('cpmi_mart_countries') }} where cashless_per_inhabitant is not null
)
select l.year, count(m.country) as countries
from latest as l
left join {{ ref('cpmi_mart_countries') }} as m
    on m.year = l.year and m.kind = 'country' and m.cashless_per_inhabitant is not null
group by l.year
having count(m.country) < 20
