{#- Use a model's +schema as is (aei, aidc), not dbt's default <target schema>_<schema> (main_aei). -#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {{ custom_schema_name | trim if custom_schema_name else target.schema }}
{%- endmacro %}
