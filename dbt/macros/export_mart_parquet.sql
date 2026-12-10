{#- A pipeline's marts as parquet in the Hugging Face S3 bucket, readable without dbt or the lake's catalog:
    s3://<DATALAB_S3_CURATED_BUCKET>/<folder>/mart/<model name without its prefix>.parquet, e.g.
    aei_mart_global_trends -> s3://data-lab-curated/anthropic-economic-index/mart/global_trends.parquet -#}

{% macro mart_parquet_path(folder, name) -%}
s3://{{ env_var("DATALAB_S3_CURATED_BUCKET", "data-lab-curated") }}/{{ folder }}/mart/{{ name }}.parquet
{%- endmacro %}

{#- The curated step of every source's Dagster pipeline (one asset per file), or by hand:
        dbt run-operation export_marts --target prod --args '{folder: anthropic-economic-index}'
        dbt run-operation export_marts --target prod --args '{folder: anthropic-economic-index, marts: [global_trends]}'
    Copies every mart of models/<folder>/mart/ (or only `marts`, named without their prefix) from the
    tables the last build left, and logs one line per file, `export_marts {"mart": ..., "rows": ...,
    "path": ...}`, which the Dagster step reads. -#}
{% macro export_marts(folder, marts=none) %}
    {%- if execute -%}
        {%- set found = [] -%}
        {%- for node in graph.nodes.values()
            if node.resource_type == "model" and node.fqn[1:3] == [folder, "mart"] -%}
            {%- set name = node.name.split("_mart_", 1)[1] -%}
            {%- if marts is none or name in marts -%}
                {%- do found.append(name) -%}
                {%- set relation = api.Relation.create(database=node.database, schema=node.schema, identifier=node.alias) -%}
                {%- set path = mart_parquet_path(folder, name) -%}
                {%- set result = run_query("copy (select * from " ~ relation ~ ") to '" ~ path ~ "' (format parquet, compression zstd)") -%}
                {%- do log("export_marts " ~ tojson({"mart": name, "rows": result.columns[0].values()[0] | int, "path": path}), info=True) -%}
            {%- endif -%}
        {%- endfor -%}
        {%- set missing = (marts or []) | reject("in", found) | list -%}
        {%- if missing or not found -%}
            {{ exceptions.raise_compiler_error("export_marts: no mart named " ~ (missing or marts or "anything") ~ " in models/" ~ folder ~ "/mart/") }}
        {%- endif -%}
    {%- endif -%}
{% endmacro %}
