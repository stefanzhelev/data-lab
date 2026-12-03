-- The metrics' published values: one row per country, year and metric (fas_calc_metrics), with the
-- IMF's series name. Rows without a value are dropped, and with them the empty duplicates the API
-- lists for some series (no unit, no values). is_implausible marks values above the metric's
-- max_plausible, scaling or reporting errors the marts leave out.
select
    o.country,
    o.year,
    m.metric,
    o.value,
    coalesce(o.value > m.max_plausible, false) as is_implausible,
    o.series_name
from {{ ref('fas_src_observations') }} as o
join {{ ref('fas_calc_metrics') }} as m
    using (indicator, sector, counterparty_sector, sex, transformation)
where o.value is not null and o.year is not null
