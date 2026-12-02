select data_center, event_date, count(*) as n
from {{ ref('aidc_src_timelines') }}
group by all
having count(*) > 1
