-- Share of conversations per O*NET task, worldwide, for every release and source.
-- The weekly releases name tasks in lower case and count conversations with no task ("none") in the
-- denominator; the monthly release leaves those out, so they are taken out here too. Tasks held back for
-- privacy stay in the denominator in both (weekly: "not_classified"; monthly: unpublished), so a
-- period's task_pct sums to less than 100.
-- Tasks are matched across releases on task_key, the statement's letters and digits in lower case.
-- The same statement can belong to several occupations (one O*NET task id each, and in the weekly
-- releases slightly different punctuation): its shares are added up, one row per task_key.
with weekly as (
    select
        release, source_id, date_start, date_end,
        cluster_name as task_name,
        null::varchar as onet_task_id,
        value * 100 / (
            sum(value) over w
            - coalesce(sum(value) filter (where cluster_name = 'none') over w, 0)
        ) as task_pct,
        cluster_name in ('none', 'not_classified') as is_unclassified
    from {{ ref('aei_src_weekly') }}
    where geography = 'global'
        and facet = 'onet_task'
        and variable = 'onet_task_pct'
    window w as (partition by release, source_id)
),

monthly as (
    select
        release, source_id, date_start, date_end,
        node_name as task_name,
        node_external_id as onet_task_id,
        value as task_pct,
        false as is_unclassified
    from {{ ref('aei_src_monthly') }}
    where geo_level = 'global'
        and category_name = 'onet'
        and hierarchy_level = 0
        and metric_id = 'pct'
),

tasks as (
    select * from weekly where not is_unclassified
    union all
    select * from monthly
)

select
    t.release,
    t.source_id,
    p.cadence,
    t.date_start,
    t.date_end,
    p.period_label,
    regexp_replace(lower(trim(t.task_name)), '[^a-z0-9]', '', 'g') as task_key,
    min(t.task_name) as task_name,
    string_agg(distinct t.onet_task_id, ',' order by t.onet_task_id) as onet_task_ids,
    sum(t.task_pct) as task_pct
from tasks as t
inner join {{ ref('aei_calc_periods') }} as p
    on t.release = p.release
    and t.source_id = p.source_id
    and t.date_start = p.date_start
group by all
