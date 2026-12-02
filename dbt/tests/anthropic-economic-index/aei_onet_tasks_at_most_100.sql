-- Task shares per source and period: at most 100 (privacy-suppressed tasks stay in the denominator),
-- and a task appears once.
select source_id, date_start, sum(task_pct) as total, count(*) - count(distinct task_key) as duplicate_tasks
from {{ ref('aei_mart_onet_tasks') }}
group by all
having sum(task_pct) > 100.05 or count(*) <> count(distinct task_key)
