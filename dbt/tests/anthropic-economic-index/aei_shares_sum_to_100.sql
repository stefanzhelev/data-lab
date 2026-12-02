-- Use cases, collaboration patterns and the two collaboration buckets each add up to 100 per source,
-- period and geography (the monthly release rounds to 2 decimals, hence the tolerance).
select source_id, date_start, geo_id, metric_group, sum(value) as total
from {{ ref('aei_calc_overall_metrics') }}
where metric_group in ('use_case', 'collaboration', 'collaboration_bucket')
group by all
having abs(sum(value) - 100) > 0.2
