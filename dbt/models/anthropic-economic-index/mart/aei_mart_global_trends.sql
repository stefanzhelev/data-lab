-- Worldwide metrics per source and period, all releases: the long table behind the trend charts.
-- in_all_releases marks the metrics every release has for that source, the ones a trend line can span.
with global as (
    select * from {{ ref('aei_calc_overall_metrics') }}
    where geo_level = 'global'
        and not (metric_id in ('usage_pct', 'usage_per_capita_index'))  -- 100 and 1 by definition
),

releases as (
    select source_id, count(distinct release) as n_releases
    from {{ ref('aei_calc_periods') }}
    group by source_id
),

coverage as (
    select
        g.source_id,
        g.metric_id,
        count(distinct g.release) = any_value(r.n_releases) as in_all_releases
    from global as g
    inner join releases as r using (source_id)
    group by g.source_id, g.metric_id
)

select
    g.source_id,
    g.product,
    g.release,
    g.cadence,
    g.date_start,
    g.date_end,
    g.period_label,
    g.metric_group,
    g.metric_id,
    round(g.value, 4) as value,
    c.in_all_releases
from global as g
inner join coverage as c using (source_id, metric_id)
order by g.source_id, g.metric_id, g.date_start
