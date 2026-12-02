-- O*NET tasks per source and period, worldwide: share of classified conversations and rank.
-- task_name is the latest release's wording (the weekly releases have it in lower case only),
-- onet_task_ids (comma-separated) come from the monthly release, when the task is in it.
with tasks as (
    select * from {{ ref('aei_calc_onet_tasks') }}
),

names as (
    select
        task_key,
        arg_max(task_name, date_start) as task_name,
        max(onet_task_ids) as onet_task_ids
    from tasks
    group by task_key
)

select
    t.source_id,
    t.release,
    t.cadence,
    t.date_start,
    t.date_end,
    t.period_label,
    t.task_key,
    n.onet_task_ids,
    n.task_name,
    rank() over (partition by t.source_id, t.date_start order by t.task_pct desc) as task_rank,
    round(t.task_pct, 4) as task_pct
from tasks as t
inner join names as n using (task_key)
order by t.source_id, t.date_start, task_rank
