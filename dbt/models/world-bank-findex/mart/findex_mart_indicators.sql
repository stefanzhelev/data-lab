-- One row per economy, survey round and indicator modelled (findex_calc_indicators), all adults: the
-- share of adults, the indicator's theme and label, the economy's kind, region and income group, and
-- for countries their rank in the round among the countries with a value (1 = highest) and whether it
-- is their latest round with the indicator. adult_population (15+, the latest the database has) is for
-- turning shares into people.
with v as (
    select * from {{ ref('findex_calc_values') }} where split = 'all'
)
select
    v.economy,
    e.economy_short as economy_name,
    e.kind,
    e.region,
    e.income_group,
    e.adult_population,
    v.wave,
    v.survey_year,
    i.theme,
    i.theme_order,
    v.indicator,
    i.label,
    v.value,
    case when e.kind = 'country'
        then rank() over (partition by v.indicator, v.wave, e.kind = 'country' order by v.value desc)
    end as rank_in_wave,
    case when e.kind = 'country'
        then count(*) over (partition by v.indicator, v.wave, e.kind = 'country')
    end as countries_in_wave,
    v.wave = max(v.wave) over (partition by v.economy, v.indicator) as is_latest
from v
join {{ ref('findex_calc_indicators') }} as i using (indicator)
join {{ ref('findex_calc_economies') }} as e using (economy)
