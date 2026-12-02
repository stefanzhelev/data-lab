-- One value per source x period x geography x metric.
select source_id, date_start, geo_level, geo_id, metric_id, count(*) as n
from {{ ref('aei_calc_overall_metrics') }}
group by all
having count(*) > 1
