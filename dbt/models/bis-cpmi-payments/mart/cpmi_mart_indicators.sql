-- Every series of the CPMI comparative tables, long: one row per economy, series and year, with the
-- series' table in the BIS's publication, indicator, measure, unit and breakdown, and the value in plain
-- units (USD, numbers, persons; ratios as published). For the countries (not the euro area) the rank
-- among the countries with a value that year (1 = highest), and whether it is the economy's latest
-- year with the series. is_corrected marks the values cpmi_calc_values corrects (France's number of
-- cashless payments in 2020, the United Kingdom's value in 2014-15: the BIS's totals are below the sum of
-- their instruments); the ranks are of the corrected values.
select
    v.country,
    c.country_name,
    c.kind,
    v.year,
    s.table_id,
    v.series_key,
    s.indicator,
    s.indicator_label,
    s.measure_label,
    s.unit,
    s.unit_label,
    s.breakdown,
    s.breakdown_label,
    s.label,
    v.value,
    v.is_corrected,
    case when c.kind = 'country'
        then rank() over (partition by v.series_key, v.year, c.kind = 'country' order by v.value desc)
    end as rank_in_year,
    case when c.kind = 'country'
        then count(*) over (partition by v.series_key, v.year, c.kind = 'country')
    end as countries_in_year,
    v.year = max(v.year) over (partition by v.country, v.series_key) as is_latest
from {{ ref('cpmi_calc_values') }} as v
join {{ ref('cpmi_calc_series') }} as s using (series_key)
join {{ ref('cpmi_calc_countries') }} as c using (country)
