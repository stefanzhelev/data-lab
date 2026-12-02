select data_center, month_end, count(*) as n
from {{ ref('aidc_calc_site_monthly') }}
group by all
having count(*) > 1
