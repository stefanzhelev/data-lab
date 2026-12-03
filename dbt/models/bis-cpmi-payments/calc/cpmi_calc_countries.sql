-- The economies the CPMI reports on: 26 countries (the CPMI's members) and the euro area, which
-- overlaps six of them (Belgium, France, Germany, Italy, the Netherlands, Spain) and is kept apart from
-- the countries in rankings and totals.
select
    country,
    any_value(country_name) as country_name,
    case when country = 'XM' then 'euro area' else 'country' end as kind,
    country in ('BE', 'DE', 'ES', 'FR', 'IT', 'NL') as in_euro_area,
    min(year) as first_year,
    max(year) as last_year
from {{ ref('cpmi_src_comparative') }}
group by country
