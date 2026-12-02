select date_start, iso_alpha_3, count(*) as n
from {{ ref('aei_mart_country_usage') }}
group by all
having count(*) > 1
