-- Reads five models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'euai_mart_adoption_gap'}}}) }}
-- Each mart's grain.
select 'adoption_gap' as mart, geo || '/' || year as grain, count(*) as n
from {{ ref('euai_mart_adoption_gap') }} group by all having count(*) > 1
union all
select 'sectors', geo || '/' || year || '/' || nace_r2, count(*)
from {{ ref('euai_mart_sectors') }} group by all having count(*) > 1
union all
select 'technologies', geo || '/' || year || '/' || indic_is, count(*)
from {{ ref('euai_mart_technologies') }} group by all having count(*) > 1
union all
select 'barriers', geo || '/' || year || '/' || indic_is, count(*)
from {{ ref('euai_mart_barriers') }} group by all having count(*) > 1
union all
select 'individuals', geo || '/' || year || '/' || ind_type, count(*)
from {{ ref('euai_mart_individuals') }} group by all having count(*) > 1
