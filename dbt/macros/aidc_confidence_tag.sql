{#- Epoch AI tags owners, users and projects with a confidence: "Oracle #likely". These split one tagged
    value into the name and the tag (confident, likely or speculative; null when untagged). -#}
{% macro aidc_untagged(column) -%}
    nullif(trim(regexp_replace({{ column }}, '\s*#\w+\s*$', '')), '')
{%- endmacro %}

{% macro aidc_tag(column) -%}
    nullif(regexp_extract({{ column }}, '#(\w+)\s*$', 1), '')
{%- endmacro %}
