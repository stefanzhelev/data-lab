-- The adoption gap, one row per country (or aggregate) and survey year: the share of enterprises using
-- at least one AI technology (10+ persons employed, all sectors), by size class, its distance from the
-- EU, and the share of people who used generative AI tools (16-74, surveyed from 2025 only). Shares are
-- percentages; gaps are percentage points.
with ent as (
    select
        geo,
        year,
        max(value) filter (where size_emp = 'GE10') as enterprises_ai_pct,
        max(value) filter (where size_emp = '10-49') as small_ai_pct,
        max(value) filter (where size_emp = '50-249') as medium_ai_pct,
        max(value) filter (where size_emp = 'GE250') as large_ai_pct
    from {{ ref('euai_calc_enterprises') }}
    where indic_is = 'E_AI_TANY' and unit = 'PC_ENT' and nace_r2 = 'C10-S951_X_K'
    group by all
),

ind as (
    select
        geo,
        year,
        max(value) filter (where indic_is = 'I_IUAI') as individuals_genai_pct,
        max(value) filter (where indic_is = 'I_IUAIWP') as individuals_genai_work_pct
    from {{ ref('euai_src_individuals') }}
    where ind_type = 'IND_TOTAL' and unit = 'PC_IND' and value is not null
    group by all
),

joined as (
    select
        coalesce(e.geo, i.geo) as geo,
        coalesce(e.year, i.year) as year,
        e.enterprises_ai_pct,
        e.small_ai_pct,
        e.medium_ai_pct,
        e.large_ai_pct,
        i.individuals_genai_pct,
        i.individuals_genai_work_pct
    from ent as e
    full join ind as i using (geo, year)
),

eu as (
    select year, enterprises_ai_pct as eu_enterprises_ai_pct, individuals_genai_pct as eu_individuals_genai_pct
    from joined
    where geo = 'EU27_2020'
)

select
    j.year,
    j.geo,
    g.geo_name,
    g.geo_type,
    j.enterprises_ai_pct,
    j.small_ai_pct,
    j.medium_ai_pct,
    j.large_ai_pct,
    round(j.large_ai_pct - j.small_ai_pct, 2) as size_gap_pp,
    eu.eu_enterprises_ai_pct,
    round(j.enterprises_ai_pct - eu.eu_enterprises_ai_pct, 2) as enterprises_gap_to_eu_pp,
    case when g.geo_type = 'eu_member' and j.enterprises_ai_pct is not null then
        rank() over (
            partition by j.year, g.geo_type = 'eu_member' and j.enterprises_ai_pct is not null
            order by j.enterprises_ai_pct desc
        )
    end as enterprises_eu_rank,
    j.individuals_genai_pct,
    j.individuals_genai_work_pct,
    eu.eu_individuals_genai_pct,
    round(j.individuals_genai_pct - eu.eu_individuals_genai_pct, 2) as individuals_gap_to_eu_pp
from joined as j
inner join {{ ref('euai_calc_geo') }} as g using (geo)
left join eu using (year)
order by j.year, j.enterprises_ai_pct desc nulls last, j.geo
