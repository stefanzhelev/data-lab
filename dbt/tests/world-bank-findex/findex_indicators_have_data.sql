-- Reads two models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'findex_mart_indicators'}}}) }}
-- Every indicator modelled has values for at least 30 countries in its latest round: fewer means the
-- World Bank renamed or dropped the column it names (findex_calc_indicators), and the page would
-- quietly lose a chart.
with latest as (
    select indicator, max(wave) as wave
    from {{ ref('findex_mart_indicators') }}
    group by indicator
)
select i.indicator, count(distinct m.economy) as countries
from {{ ref('findex_calc_indicators') }} as i
left join latest as l using (indicator)
left join {{ ref('findex_mart_indicators') }} as m
    on m.indicator = i.indicator and m.wave = l.wave and m.kind = 'country'
group by all
having count(distinct m.economy) < 30
