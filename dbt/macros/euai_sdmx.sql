{#- The columns every Eurostat SDMX-CSV file shares, typed: which dataset (from DATAFLOW,
    "ESTAT:ISOC_EB_AI(1.0)" -> isoc_eb_ai), its last update (written yy/mm/dd hh:mm:ss), the
    country or aggregate, the year, the indicator, its unit, the value and its flags. -#}
{% macro euai_sdmx_columns() -%}
    lower(regexp_extract("DATAFLOW", ':([^(]+)\(', 1)) as dataset,
    strptime("LAST UPDATE", '%y/%m/%d %H:%M:%S') as last_update,
    geo,
    "TIME_PERIOD"::integer as year,
    indic_is,
    unit,
    try_cast("OBS_VALUE" as double) as value,
    "OBS_FLAG" as obs_flag,
    "CONF_STATUS" as conf_status
{%- endmacro %}
