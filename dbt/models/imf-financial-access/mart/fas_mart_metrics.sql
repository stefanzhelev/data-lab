-- One row per country, year and metric (fas_calc_metrics), plausible values only: the value with the
-- metric's section, label and unit, the country's rank that year among the countries reporting it
-- (1 = highest), and whether it is the country's latest year for the metric.
with v as (
    select * from {{ ref('fas_calc_metric_values') }} where not is_implausible
)
select
    v.country,
    c.country_name,
    v.year,
    m.section,
    v.metric,
    m.label,
    m.unit,
    v.value,
    rank() over (partition by v.metric, v.year order by v.value desc) as rank_in_year,
    count(*) over (partition by v.metric, v.year) as countries_in_year,
    v.year = max(v.year) over (partition by v.country, v.metric) as is_latest
from v
join {{ ref('fas_calc_metrics') }} as m using (metric)
join {{ ref('fas_calc_countries') }} as c using (country)
