{#- The data platforms benchmark's duckdb_lake platform (--target duckdb_lake): plain DuckDB as a data lake for
    one writer and many readers. Every model is parquet in S3 and a view over it in a DuckDB file; the file holds
    nothing but those views (no data), so it is uploaded as the lake's catalog after the run
    (dagster/data_lab_dagster/platforms.py) and readers attach it read only, from S3:

        attach 's3://<curated>/data-platforms/duckdb_lake/tpch/sf<scale>/catalog/latest.duckdb' as lake (read_only)

    The views are generated from this project, which git keeps: a lost catalog is rebuilt by a dbt run, not
    restored from a backup. There is one copy of the data, replaced in place; uploading the catalog is the
    run's commit (one PUT, atomic: a reader attaches the old file or the new one).

    Where a model has `plat_partition_by` (its config in _plat_models.yml), its parquet is hive-partitioned by
    that column, a month: <model>/<column>=<yyyy-mm-01>/data_0.parquet. With the var plat_period (yyyy-mm),
    the partitioned models build that month only (plat_period_filter()) and replace its folder's file; the
    view reads every month in S3, so the catalog sees all of them whichever month a run built. Models without
    a partition column are rebuilt whole every run: the dimensions, and the marts, which aggregate the views
    over every month.

    Two things dbt-duckdb's own `external` materialization does that this one does not:
    - a result with no rows is not written as one row of nulls (partitioned, that row would land in a
      <column>=NULL folder every reader sees): a partitioned model writes nothing, an unpartitioned one a
      file with no rows;
    - it does not build the result into a table first: COPY writes the query straight to S3.

    A full run starts from an empty folder (the Dagster step deletes it), so no month a run no longer has
    is left behind. A month's run replaces that month's data_0.parquet: DuckDB writes one file per folder
    while there are no more months than partitioned_write_max_open_files (100; TPC-H has 80). -#}

{% materialization plat_lake, adapter="duckdb" %}
    {%- set partition_by = config.get("plat_partition_by") -%}
    {%- set location = plat_lake_location(this) -%}
    {%- set files = location ~ ("/*/*.parquet" if partition_by else "/*.parquet") -%}
    {%- set target_relation = this.incorporate(type="view") -%}
    {%- set existing = load_cached_relation(this) -%}

    {{ run_hooks(pre_hooks, inside_transaction=False) }}
    {{ run_hooks(pre_hooks, inside_transaction=True) }}

    {#- Partitioned: into the model's folder, one file per month folder; overwrite_or_ignore writes into a
        folder that exists, replacing the months written, keeping the others. Otherwise one file. -#}
    {% call statement("copy", fetch_result=True) -%}
        {%- if partition_by %}
        copy ({{ sql }}) to '{{ location }}'
            (format parquet, compression zstd, partition_by ({{ partition_by }}), overwrite_or_ignore true, filename_pattern 'data_{i}')
        {%- else %}
        copy ({{ sql }}) to '{{ location }}/data_0.parquet' (format parquet, compression zstd)
        {%- endif %}
    {%- endcall %}
    {%- set rows = load_result("copy")["data"][0][0] | int -%}

    {#- The view: every file there is. None yet (a partitioned model's first run had no rows): the query's
        columns, no rows. -#}
    {%- set found = run_query("select count(*) from glob('" ~ files ~ "')").columns[0].values()[0] | int -%}
    {%- if existing is not none and existing.type != "view" -%}
        {{ adapter.drop_relation(existing) }}
    {%- endif -%}
    {% call statement("main") -%}
        create or replace view {{ target_relation }} as
        {% if found > 0 -%}
            select * from read_parquet('{{ files }}'{{ ", hive_partitioning = true" if partition_by }})
        {%- else -%}
            select * from ({{ sql }}) limit 0
        {%- endif %}
    {%- endcall %}
    {% do log("plat_lake " ~ tojson({"model": this.identifier, "rows": rows, "files": found, "path": location}), info=True) %}

    {{ run_hooks(post_hooks, inside_transaction=True) }}
    {{ adapter.commit() }}
    {{ run_hooks(post_hooks, inside_transaction=False) }}
    {{ return({"relations": [target_relation]}) }}
{% endmaterialization %}

{#- A model's folder in S3: s3://<curated>/data-platforms/duckdb_lake/tpch/sf<scale>/lake/<model> -#}
{% macro plat_lake_location(relation) -%}
    {{- return("s3://" ~ env_var("DATALAB_S3_CURATED_BUCKET", "data-lab-curated") ~ "/" ~ plat_prefix() ~ "/lake/" ~ relation.identifier) -}}
{%- endmacro %}

{#- The month column a partitioned model is split by, on duckdb_lake only (", <month> as <name>"); nothing
    on the other platforms, whose tables keep the same columns as before. -#}
{% macro plat_partition_column(name, column) -%}
    {%- if target.name == "duckdb_lake" -%}
        , {{ plat_month(column) }} as {{ name }}
    {%- endif -%}
{%- endmacro %}

{#- With the var plat_period (yyyy-mm): only that month of a partitioned model ("where <month of column> =
    <the month>"). Nothing without it: the benchmark builds every month in one run, as the other platforms do. -#}
{% macro plat_period_filter(column) -%}
    {%- set period = var("plat_period", none) -%}
    {%- if period -%}
        {%- if not modules.re.fullmatch("[0-9]{4}-[0-9]{2}", period | string) -%}
            {{ exceptions.raise_compiler_error("plat_period must be yyyy-mm, got " ~ period) }}
        {%- endif -%}
        where {{ plat_month(column) }} = date '{{ period }}-01'
    {%- endif -%}
{%- endmacro %}
