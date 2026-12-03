-- The CPMI comparative tables (WS_CPMI_CT1) as published, typed: one row per reporting country,
-- series and year with a value. A series is an indicator, measure (number or value) and unit, by up to
-- one breakdown: payment instrument, cash withdrawal or deposit, terminal or card type ("Z: Not
-- applicable" where it has none). Values are as published, in units of 10^unit_mult ("6: Millions");
-- "NaN" (data exist but were not collected) is dropped.
select
    "TABLE:Table" as table_id,
    {{ cpmi_code('REP_CTY:Reporting country') }} as country,
    {{ cpmi_label('REP_CTY:Reporting country') }} as country_name,
    {{ cpmi_code('INDICATOR_CT:Indicator (comparative table)') }} as indicator,
    {{ cpmi_label('INDICATOR_CT:Indicator (comparative table)') }} as indicator_label,
    {{ cpmi_code('MEASURE:Measure') }} as measure,
    {{ cpmi_label('MEASURE:Measure') }} as measure_label,
    {{ cpmi_code('UNIT_MEASURE:Unit of measure') }} as unit,
    {{ cpmi_label('UNIT_MEASURE:Unit of measure') }} as unit_label,
    {{ cpmi_code('UNIT_MULT:Unit Multiplier') }}::integer as unit_mult,
    {{ cpmi_code('INSTRUMENT_TYPE_CT:Instrument type (comparative table)') }} as instrument,
    {{ cpmi_label('INSTRUMENT_TYPE_CT:Instrument type (comparative table)') }} as instrument_label,
    {{ cpmi_code('WITH_AND_DEP:Withdrawals and deposits') }} as withdrawal,
    {{ cpmi_label('WITH_AND_DEP:Withdrawals and deposits') }} as withdrawal_label,
    {{ cpmi_code('TERMINAL_TYPE_CT:Terminal type (comparative table)') }} as terminal,
    {{ cpmi_label('TERMINAL_TYPE_CT:Terminal type (comparative table)') }} as terminal_label,
    {{ cpmi_code('CARD_TYPE:Card type') }} as card,
    {{ cpmi_label('CARD_TYPE:Card type') }} as card_label,
    "TIME_PERIOD:Time period or range"::integer as year,
    "OBS_VALUE:Observation Value"::double as value,
    {{ cpmi_code('OBS_STATUS:Observation Status') }} as obs_status,
    "TITLE_TS:Title (tseries level)" as title
from {{ source('cpmi_raw', 'ct1') }}
where "OBS_VALUE:Observation Value" not in ('', 'NaN')
