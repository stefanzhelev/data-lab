-- The weekly buckets are derived the way the monthly release defines them: check that definition
-- against the monthly release's own published buckets (rounding tolerance).
with m as (
    select source_id, date_start, geo_id, metric_id, value
    from {{ ref('aei_calc_overall_metrics') }}
    where cadence = 'month' and geo_level = 'global'
),

p as (
    select
        source_id, date_start, geo_id,
        max(value) filter (where metric_id = 'collaboration_bucket_augmentation_pct') as published,
        (sum(value) filter (where metric_id in (
            'collaboration_task_iteration_pct', 'collaboration_learning_pct', 'collaboration_validation_pct'
        ))) * 100 / (100 - max(value) filter (where metric_id = 'collaboration_none_pct')) as derived
    from m
    group by all
)

select * from p where abs(published - derived) > 0.1
