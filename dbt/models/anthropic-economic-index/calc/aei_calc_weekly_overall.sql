-- The weekly releases' whole-geography figures, renamed to the monthly release's metric_ids so the
-- two can be stacked (category "overall" there):
--   * geographies: ISO2 countries -> ISO3; state_us "CA" -> subregion "US-CA"; country-state as is
--   * usage_pct as published: unlocated usage (not_classified, ~16% of countries' total) stays in the
--     denominator, as in the monthly release (USA 22.2% in Feb 2026, 21.0% in Apr 2026)
--   * shares: the published percentages include unclassified rows (not_classified, and "none" outside
--     collaboration, where "none" is a real pattern); the monthly release leaves them out, so they are
--     taken out of the denominator here: value * 100 / (total - unclassified)
--   * collaboration buckets, as the monthly release defines them, over the classified patterns minus "none":
--     automation = directive + feedback loop, augmentation = task iteration + learning + validation
--   * means: <facet>_mean, unchanged
with src as (
    select * from {{ ref('aei_src_weekly') }}
    where facet not like '%::%'  -- intersections (task x pattern) have no monthly equivalent at this grain
),

iso as (
    select * from {{ ref('aei_src_iso_country_codes') }}
),

geo as (
    select
        src.*,
        case src.geography when 'global' then 'global' when 'country' then 'country' else 'subregion' end as geo_level,
        case
            when src.geography = 'global' then 'GLOBAL'
            when src.geography = 'country' then iso.iso_alpha_3
            when src.geography = 'state_us' then 'US-' || src.geo_id
            else src.geo_id
        end as geo_id_mapped
    from src
    left join iso
        on src.geography = 'country'
        and src.geo_id = iso.iso_alpha_2
    where src.geo_id not in ('not_classified', 'NONE')
        and src.geo_id not like '%-not_classified'
),

usage as (
    -- usage_pct: share of the parent geography (global for countries, the country for subregions)
    select
        release, source_id, date_start, date_end, geo_level, geo_id_mapped as geo_id,
        'usage_pct' as metric_id,
        value
    from geo
    where facet in ('country', 'country-state', 'state_us')
        and variable = 'usage_pct'
),

shares as (
    select
        release, source_id, date_start, date_end, geo_level, geo_id_mapped as geo_id, facet, cluster_name,
        value * 100 / nullif(
            sum(value) over w
            - coalesce(sum(value) filter (
                where cluster_name = 'not_classified' or (cluster_name = 'none' and facet <> 'collaboration')
            ) over w, 0),
            0
        ) as pct
    from geo
    where facet in ('use_case', 'collaboration', 'multitasking', 'human_only_ability', 'task_success')
        and variable = facet || '_pct'
        and geo_id_mapped is not null
    window w as (partition by release, source_id, geo_level, geo_id_mapped, facet)
),

classified as (
    select * from shares
    where cluster_name <> 'not_classified'
        and not (cluster_name = 'none' and facet <> 'collaboration')
),

share_metrics as (
    select
        release, source_id, date_start, date_end, geo_level, geo_id,
        case
            when facet = 'use_case' then 'use_case_' || cluster_name || '_pct'
            when facet = 'collaboration' then 'collaboration_' || replace(cluster_name, ' ', '_') || '_pct'
            else facet || '_pct'  -- yes/no facets: the share of "yes"
        end as metric_id,
        pct as value
    from classified
    where facet in ('use_case', 'collaboration') or cluster_name = 'yes'
),

buckets as (
    select
        release, source_id, date_start, date_end, geo_level, geo_id,
        unnest(['collaboration_bucket_automation_pct', 'collaboration_bucket_augmentation_pct']) as metric_id,
        unnest([
            sum(pct) filter (where cluster_name in ('directive', 'feedback loop')),
            sum(pct) filter (where cluster_name in ('task iteration', 'learning', 'validation'))
        ]) * 100 / nullif(sum(pct) filter (where cluster_name <> 'none'), 0) as value
    from classified
    where facet = 'collaboration'
    group by release, source_id, date_start, date_end, geo_level, geo_id
),

means as (
    select
        release, source_id, date_start, date_end, geo_level, geo_id_mapped as geo_id,
        variable as metric_id,
        value
    from geo
    where facet in ('ai_autonomy', 'ai_education_years', 'human_education_years', 'human_only_time', 'human_with_ai_time')
        and variable = facet || '_mean'
        and geo_id_mapped is not null
)

select * from usage
union all
select * from share_metrics
union all
select * from buckets
union all
select * from means
