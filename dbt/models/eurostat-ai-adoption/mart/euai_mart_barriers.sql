-- Why enterprises that considered AI don't use it, per country and year (2023 on): the share of
-- enterprises that ever considered using an AI technology but use none, citing each reason (10+
-- persons employed, all sectors). An enterprise can cite several, so the shares don't add up to 100.
select
    e.year,
    e.geo,
    g.geo_name,
    g.geo_type,
    e.indic_is,
    l.short_label as barrier,
    e.value as pct_of_considered,
    e.obs_flag
from {{ ref('euai_calc_enterprises') }} as e
inner join {{ ref('euai_calc_geo') }} as g using (geo)
left join {{ ref('euai_calc_labels') }} as l on l.dimension = 'indic_is' and l.code = e.indic_is
where e.unit = 'PC_ENT_AI_EC' and e.size_emp = 'GE10' and e.nace_r2 = 'C10-S951_X_K'
    and e.indic_is like 'E\_AI\_B%' escape '\'
order by e.year, e.geo, e.indic_is
