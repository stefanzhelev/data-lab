-- One value per economy, series and year: two would mean the BIS published a series in two tables of
-- its publication with different values, or a dimension the series key leaves out (cpmi_calc_series).
select country, series_key, year, count(*) as n
from {{ ref('cpmi_calc_values') }}
group by all
having count(*) > 1
