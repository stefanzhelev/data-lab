-- Reads two models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'fas_calc_metric_values'}}}) }}
-- Every metric modelled has values for at least 30 countries: fewer means the IMF renamed or dropped
-- a code the metric names (fas_calc_metrics), and the page would quietly lose a chart.
select m.metric, count(distinct v.country) as countries
from {{ ref('fas_calc_metrics') }} as m
left join {{ ref('fas_calc_metric_values') }} as v using (metric)
group by all
having count(distinct v.country) < 30
