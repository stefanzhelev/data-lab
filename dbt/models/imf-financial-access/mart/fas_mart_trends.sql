-- One row per metric and year: how many countries report it, and the spread of their values (the
-- quartiles and the median), plausible values only. The countries reporting change from year to
-- year, so a change in the median is partly one of who reports.
select
    m.section,
    v.metric,
    m.label,
    m.unit,
    v.year,
    count(*) as countries,
    quantile_cont(v.value, 0.25) as p25,
    median(v.value) as median,
    quantile_cont(v.value, 0.75) as p75
from {{ ref('fas_calc_metric_values') }} as v
join {{ ref('fas_calc_metrics') }} as m using (metric)
where not v.is_implausible
group by all
