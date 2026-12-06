-- One row per country and year in the mart.
select country, year, count(*) as n
from {{ ref('energy_mart_country_year') }}
group by country, year
having count(*) > 1
