-- One row per release, source and period: the weekly releases cover one week each, the monthly
-- release two calendar months. date_end is exclusive in both.
with weekly as (
    select distinct release, source_id, product, date_start, date_end, 'week' as cadence
    from {{ ref('aei_src_weekly') }}
),

monthly as (
    select distinct
        release,
        source_id,
        case source_id
            when 'claude_ai' then 'Claude chat and Cowork (Free, Pro, and Max)'
            else '1P API (excluding Claude Code)'
        end as product,
        date_start,
        date_end,
        'month' as cadence
    from {{ ref('aei_src_monthly') }}
),

periods as (
    select * from weekly
    union all
    select * from monthly
)

select
    release,
    source_id,
    product,
    cadence,
    date_start,
    date_end,
    case cadence
        when 'month' then strftime(date_start, '%b %Y')
        else strftime(date_start, '%b %-d') || '–' || strftime(date_end - interval 1 day, '%-d, %Y')
    end as period_label
from periods
