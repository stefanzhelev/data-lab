{#- The BIS's flat CSV writes every coded column as "CODE: Label" ("B: Credit transfers") under a
    header of the same shape ("INSTRUMENT_TYPE_CT:Instrument type (comparative table)"). These take
    one such column, by its header, and give its code or its label. -#}
{% macro cpmi_code(column) -%}
    nullif(trim(split_part("{{ column }}", ':', 1)), '')
{%- endmacro %}

{% macro cpmi_label(column) -%}
    nullif(trim(regexp_extract("{{ column }}", '^[^:]*:\s*(.*)$', 1)), '')
{%- endmacro %}
