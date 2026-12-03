-- Share of enterprises using AI per country, year and NACE Rev. 2 sector (or group of sectors), 10+
-- persons employed, with the EU's share in the same sector and year.
with s as (
    select geo, year, nace_r2, value as ai_pct, obs_flag
    from {{ ref('euai_calc_enterprises') }}
    where indic_is = 'E_AI_TANY' and unit = 'PC_ENT' and size_emp = 'GE10'
)

select
    s.year,
    s.geo,
    g.geo_name,
    g.geo_type,
    s.nace_r2,
    l.label as sector,
    s.ai_pct,
    eu.ai_pct as eu_ai_pct,
    s.obs_flag
from s
inner join {{ ref('euai_calc_geo') }} as g using (geo)
left join {{ ref('euai_calc_labels') }} as l on l.dimension = 'nace_r2' and l.code = s.nace_r2
left join s as eu on eu.geo = 'EU27_2020' and eu.year = s.year and eu.nace_r2 = s.nace_r2
order by s.year, s.geo, s.nace_r2
