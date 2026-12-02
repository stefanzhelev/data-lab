-- Generative AI use by group of individuals (16-74) per country and year: the share who used
-- generative AI tools in the last 3 months, and for work, private purposes or formal education (all
-- as shares of the group). Groups: all individuals, age, sex, education, employment, ...
with i as (
    select
        geo,
        year,
        ind_type,
        max(value) filter (where indic_is = 'I_IUAI') as genai_pct,
        max(value) filter (where indic_is = 'I_IUAIWP') as genai_work_pct,
        max(value) filter (where indic_is = 'I_IUAIPR') as genai_private_pct,
        max(value) filter (where indic_is = 'I_IUAIFE') as genai_education_pct
    from {{ ref('euai_src_individuals') }}
    where unit = 'PC_IND' and value is not null
    group by all
)

select
    i.year,
    i.geo,
    g.geo_name,
    g.geo_type,
    i.ind_type,
    l.label as individuals_group,
    i.genai_pct,
    i.genai_work_pct,
    i.genai_private_pct,
    i.genai_education_pct
from i
inner join {{ ref('euai_calc_geo') }} as g using (geo)
left join {{ ref('euai_calc_labels') }} as l on l.dimension = 'ind_type' and l.code = i.ind_type
order by i.year, i.geo, i.ind_type
