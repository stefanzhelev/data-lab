-- Share of enterprises (10+ persons employed, all sectors) using each kind of AI technology, per
-- country and year: text mining, speech recognition, language generation, image recognition, machine
-- learning, process automation, autonomous machines, picture/video/sound generation (2025 on).
select
    e.year,
    e.geo,
    g.geo_name,
    g.geo_type,
    e.indic_is,
    l.short_label as technology,
    e.value as ai_pct,
    e.obs_flag
from {{ ref('euai_calc_enterprises') }} as e
inner join {{ ref('euai_calc_geo') }} as g using (geo)
left join {{ ref('euai_calc_labels') }} as l on l.dimension = 'indic_is' and l.code = e.indic_is
where e.unit = 'PC_ENT' and e.size_emp = 'GE10' and e.nace_r2 = 'C10-S951_X_K'
    and e.indic_is in ('E_AI_TTM', 'E_AI_TSR', 'E_AI_TNLG', 'E_AI_TIR', 'E_AI_TML', 'E_AI_TPA', 'E_AI_TAR', 'E_AI_TPVSG')
order by e.year, e.geo, e.indic_is
