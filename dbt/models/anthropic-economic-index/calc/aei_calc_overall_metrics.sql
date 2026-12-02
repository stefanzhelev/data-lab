-- Whole-geography metrics of every release in one vocabulary (the monthly release's metric_ids):
-- one row per source x period x geography x metric. The weekly figures come through
-- aei_calc_weekly_overall; the monthly release's "overall" rows are already in this form.
with weekly as (
    select * from {{ ref('aei_calc_weekly_overall') }}
),

monthly as (
    select release, source_id, date_start, date_end, geo_level, geo_id, metric_id, value
    from {{ ref('aei_src_monthly') }}
    where category_name = 'overall'
),

metrics as (
    select * from weekly
    union all
    select * from monthly
)

select
    p.release,
    m.source_id,
    p.product,
    p.cadence,
    m.date_start,
    m.date_end,
    p.period_label,
    m.geo_level,
    m.geo_id,
    case
        when m.metric_id like 'usage%' then 'usage'
        when m.metric_id like 'use_case%' then 'use_case'
        when m.metric_id like 'collaboration_bucket%' then 'collaboration_bucket'
        when m.metric_id like 'collaboration%' then 'collaboration'
        when m.metric_id like 'artifact%' then 'artifact'
        when m.metric_id like '%_mean' then 'mean'
        else 'share'
    end as metric_group,
    m.metric_id,
    m.value
from metrics as m
inner join {{ ref('aei_calc_periods') }} as p
    on m.release = p.release
    and m.source_id = p.source_id
    and m.date_start = p.date_start
