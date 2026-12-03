select count(*) as n
from {{ ref('euai_calc_geo') }}
where geo_type = 'eu_member'
having count(*) <> 27
