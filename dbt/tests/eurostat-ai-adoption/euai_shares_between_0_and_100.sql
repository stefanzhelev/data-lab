-- Reads two models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'euai_calc_enterprises'}}}) }}
-- Every published value in these datasets is a percentage.
select 'enterprises' as dataset, geo, year, indic_is, unit, value
from {{ ref('euai_calc_enterprises') }}
where value < 0 or value > 100
union all
select 'individuals', geo, year, indic_is, unit, value
from {{ ref('euai_src_individuals') }}
where value < 0 or value > 100
