-- One row per economy, survey round, indicator modelled and split of the adults into two groups: the
-- share in each group and the gap between them, in percentage points. The reference group is the one
-- usually better served (men, the richest 60% of households, ages 25+, secondary education or more, in
-- the labour force, urban); gap_pp is its share minus the other group's. Rural and urban are in the
-- 2024 round only.
with v as (
    select * from {{ ref('findex_calc_values') }} where split <> 'all'
),
pairs as (
    select *
    from (values
        ('gender', 'Women and men', 'men', 'women', 'Men', 'Women'),
        ('income', 'Poorest 40% and richest 60%', 'richest 60%', 'poorest 40%', 'Richest 60%', 'Poorest 40%'),
        ('age_cat', 'Young and older adults', 'age 25+', 'ages 15-24', 'Ages 25+', 'Ages 15-24'),
        ('education', 'Primary and secondary education', 'secondary edu or more', 'prim edu or less', 'Secondary education or more', 'Primary education or less'),
        ('laborforce', 'In and out of the labour force', 'in laborforce', 'out of laborforce', 'In the labour force', 'Out of the labour force'),
        ('urbanicity', 'Rural and urban', 'urban', 'rural', 'Urban', 'Rural')
    ) as t(split, split_label, reference_group, focus_group, reference_label, focus_label)
)
select
    v.economy,
    e.economy_short as economy_name,
    e.kind,
    e.region,
    e.income_group,
    v.wave,
    i.theme,
    v.indicator,
    i.label,
    v.split,
    p.split_label,
    p.reference_group,
    p.focus_group,
    p.reference_label,
    p.focus_label,
    max(v.value) filter (where v.population_group = p.reference_group) as reference_value,
    max(v.value) filter (where v.population_group = p.focus_group) as focus_value,
    round(100 * (reference_value - focus_value), 2) as gap_pp
from v
join pairs as p using (split)
join {{ ref('findex_calc_indicators') }} as i using (indicator)
join {{ ref('findex_calc_economies') }} as e using (economy)
group by all
having reference_value is not null and focus_value is not null
