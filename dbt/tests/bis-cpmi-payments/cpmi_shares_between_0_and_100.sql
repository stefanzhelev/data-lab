-- Reads two models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'cpmi_calc_values'}}}) }}
-- Shares (in % of all cashless payments, of fast payments, of withdrawals and deposits, of M1) are
-- between 0 and 100: outside means the BIS changed the unit, and the page's shares would be off.
select v.country, v.series_key, v.year, v.value
from {{ ref('cpmi_calc_values') }} as v
join {{ ref('cpmi_calc_series') }} as s using (series_key)
where s.unit in ('J', 'K', 'L', 'M') and (v.value < 0 or v.value > 100.5)
