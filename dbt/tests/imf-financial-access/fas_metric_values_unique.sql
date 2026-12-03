-- One published value per country, year and metric: two would mean a metric matches two series.
select country, year, metric, count(*) as n
from {{ ref('fas_calc_metric_values') }}
group by all
having count(*) > 1
