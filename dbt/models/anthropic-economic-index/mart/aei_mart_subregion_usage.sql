-- Claude.ai usage per subregion (US states, and ISO 3166-2 regions elsewhere) and period:
-- share of the country's usage, and the per-capita index where published (US states, monthly release).
-- The first weekly release (2025-09-15) has US states only.
with subregion as (
    select * from {{ ref('aei_calc_overall_metrics') }}
    where geo_level = 'subregion'
        and source_id = 'claude_ai'
        and metric_id in ('usage_pct', 'usage_per_capita_index')
),

wide as (
    select
        release, cadence, date_start, date_end, period_label, geo_id as subregion_id,
        max(value) filter (where metric_id = 'usage_pct') as usage_pct,
        max(value) filter (where metric_id = 'usage_per_capita_index') as usage_per_capita_index
    from subregion
    group by all
)

select
    w.release,
    w.cadence,
    w.date_start,
    w.date_end,
    w.period_label,
    split_part(w.subregion_id, '-', 1) as iso_alpha_2,
    i.iso_alpha_3,
    i.country_name,
    w.subregion_id,
    rank() over (partition by w.date_start, split_part(w.subregion_id, '-', 1) order by w.usage_pct desc) as usage_rank,
    round(w.usage_pct, 4) as usage_pct,
    w.usage_per_capita_index
from wide as w
left join {{ ref('aei_src_iso_country_codes') }} as i
    on split_part(w.subregion_id, '-', 1) = i.iso_alpha_2
where w.usage_pct is not null
order by w.date_start, iso_alpha_2, usage_rank
