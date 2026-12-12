-- Reads two models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'aidc_mart_data_centers'}}}) }}
-- Our figures on the snapshot date, taken from the timelines, must equal Epoch's own "current" columns.
select m.data_center, m.current_it_power_mw, s.epoch_current_it_power_mw, m.current_h100e, s.epoch_current_h100e
from {{ ref('aidc_mart_data_centers') }} as m
inner join {{ ref('aidc_src_data_centers') }} as s using (data_center)
where abs(m.current_it_power_mw - coalesce(s.epoch_current_it_power_mw, 0)) > 0.01
    or abs(m.current_h100e - coalesce(s.epoch_current_h100e, 0)) > 1
    or abs(m.current_capex_busd - coalesce(s.epoch_current_capex_busd, 0)) > 0.001
