-- Claude.ai usage per country and period (the API data has no geography), one row each:
-- share of worldwide usage, the per-capita index where published (monthly release only), and the
-- country's own mix of use cases, automation and task complexity.
with country as (
    select * from {{ ref('aei_calc_overall_metrics') }}
    where geo_level = 'country'
        and source_id = 'claude_ai'
),

wide as (
    select
        release, cadence, date_start, date_end, period_label, geo_id as iso_alpha_3,
        max(value) filter (where metric_id = 'usage_pct') as usage_pct,
        max(value) filter (where metric_id = 'usage_per_capita_index') as usage_per_capita_index,
        max(value) filter (where metric_id = 'use_case_work_pct') as use_case_work_pct,
        max(value) filter (where metric_id = 'use_case_personal_pct') as use_case_personal_pct,
        max(value) filter (where metric_id = 'use_case_coursework_pct') as use_case_coursework_pct,
        max(value) filter (where metric_id = 'collaboration_bucket_automation_pct') as automation_pct,
        max(value) filter (where metric_id = 'collaboration_bucket_augmentation_pct') as augmentation_pct,
        max(value) filter (where metric_id = 'ai_autonomy_mean') as ai_autonomy_mean,
        max(value) filter (where metric_id = 'human_education_years_mean') as human_education_years_mean
    from country
    group by all
)

select
    w.release,
    w.cadence,
    w.date_start,
    w.date_end,
    w.period_label,
    w.iso_alpha_3,
    i.iso_alpha_2,
    i.country_name,
    rank() over (partition by w.date_start order by w.usage_pct desc) as usage_rank,
    round(w.usage_pct, 4) as usage_pct,
    w.usage_per_capita_index,
    round(w.use_case_work_pct, 2) as use_case_work_pct,
    round(w.use_case_personal_pct, 2) as use_case_personal_pct,
    round(w.use_case_coursework_pct, 2) as use_case_coursework_pct,
    round(w.automation_pct, 2) as automation_pct,
    round(w.augmentation_pct, 2) as augmentation_pct,
    round(w.ai_autonomy_mean, 3) as ai_autonomy_mean,
    round(w.human_education_years_mean, 3) as human_education_years_mean
from wide as w
left join {{ ref('aei_src_iso_country_codes') }} as i
    on w.iso_alpha_3 = i.iso_alpha_3
where w.usage_pct is not null
order by w.date_start, usage_rank
