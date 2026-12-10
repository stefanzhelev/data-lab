{#- DuckDB as a data lake for one writer and many readers (materialized='duckdb_lake'): every model is parquet
    in S3 and a view over it in a DuckDB file; the file holds nothing but those views (no data), so it is
    uploaded as the lake's catalog after the run and readers attach it read only, from S3. Two lakes use it:

    - the sources' pipelines (--target prod, dagster/data_lab_dagster/lake.py): every source's models in
      s3://<curated>/<folder>/lake/<model>/, and one catalog for all of them, every source a schema:

        attach 's3://<curated>/catalog/lake.duckdb' as lake (read_only);
        select * from lake.aei.aei_mart_global_trends;

    - the data platforms benchmark's duckdb_lake platform (--target duckdb_lake, platforms.py): the TPC-H
      models in s3://<curated>/data-platforms/duckdb_lake/tpch/sf<scale>/lake/<model>/, its catalog
      .../catalog/latest.duckdb.

    The views are generated from this project, which git keeps: a lost catalog is rebuilt by a dbt run, not
    restored from a backup. There is one copy of the data, replaced in place; uploading the catalog is the
    run's commit for the views (one PUT, atomic: a reader attaches the old file or the new one). The data a
    view reads is whatever is in its folder: a model rebuilt by a run that later fails is already new.

    Where a model has `plat_partition_by` (its config in _plat_models.yml), its parquet is hive-partitioned by
    that column, a year: <model>/<column>=<yyyy>/data_0.parquet. With the var plat_period (yyyy), the
    partitioned models build that year only (plat_period_filter()) and replace its folder's files; the view
    reads every year in S3, so the catalog sees all of them whichever year a run built. Models without a
    partition column are rebuilt whole every run: the dimensions, and the marts, which aggregate the views
    over every year. (By year, not month: TPC-H's seven years make 7 folders per table, where its 80 months
    made files of a few megabytes, each one more request for every query.)

    Two things dbt-duckdb's own `external` materialization does that this one does not:
    - a result with no rows is not written as one row of nulls (partitioned, that row would land in a
      <column>=NULL folder every reader sees): a partitioned model writes nothing, an unpartitioned one a
      file with no rows;
    - it does not build the result into a table first: COPY writes the query straight to S3.

    A model's `options` (dbt-duckdb's config for an external table's COPY, set for the benchmark's models in
    dbt_project.yml) are added to its COPY as they are: file_size_bytes '512MB', DuckLake's default file size,
    starts a new file, data_1.parquet and on, each time one passes it. With file_size_bytes (or partition_by,
    or per_thread_output) the model is a folder of files; without any of them, the one file data_0.parquet.

    A source's model has no options or partition: it is one file, data_0.parquet, replaced by every run.
    The benchmark's full run starts from an empty folder (the Dagster step deletes it), so no year a run no longer has
    is left behind. A year's run replaces that year's files, data_0.parquet on: one per folder while the
    year is under file_size_bytes. A year that once took more files than a later run writes keeps the extra
    ones until the next full run. -#}

{% materialization duckdb_lake, adapter="duckdb" %}
    {%- set partition_by = config.get("plat_partition_by") -%}
    {%- set options = config.get("options", {}) -%}
    {#- DuckDB writes a folder of files when a file has a size limit, a partition or one per thread -#}
    {%- set to_folder = partition_by or options.get("file_size_bytes") or options.get("per_thread_output") -%}
    {%- set location = duckdb_lake_location(this, model.fqn[1]) -%}
    {%- set files = location ~ ("/*/*.parquet" if partition_by else "/*.parquet") -%}
    {%- set target_relation = this.incorporate(type="view") -%}
    {%- set existing = load_cached_relation(this) -%}

    {{ run_hooks(pre_hooks, inside_transaction=False) }}
    {{ run_hooks(pre_hooks, inside_transaction=True) }}

    {#- Into the model's folder (data_0.parquet on, in a folder per year where partitioned): overwrite_or_ignore
        writes into a folder that exists, replacing the files written, keeping the others. Otherwise one file.
        The model's options last, as they are (strings quoted). -#}
    {%- set copy_options = ["format parquet", "compression zstd"] -%}
    {%- if to_folder -%}
        {%- do copy_options.extend(["overwrite_or_ignore true", "filename_pattern 'data_{i}'"]) -%}
    {%- endif -%}
    {%- if partition_by -%}
        {%- do copy_options.append("partition_by (" ~ partition_by ~ ")") -%}
    {%- endif -%}
    {%- for key, value in options.items() -%}
        {%- do copy_options.append(key ~ " " ~ ("'" ~ value ~ "'" if value is string else value)) -%}
    {%- endfor -%}
    {% call statement("copy", fetch_result=True) -%}
        copy ({{ sql }}) to '{{ location ~ ("" if to_folder else "/data_0.parquet") }}' ({{ copy_options | join(", ") }})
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
    {% do log("duckdb_lake " ~ tojson({"model": this.identifier, "rows": rows, "files": found, "path": location}), info=True) %}

    {{ run_hooks(post_hooks, inside_transaction=True) }}
    {{ adapter.commit() }}
    {{ run_hooks(post_hooks, inside_transaction=False) }}
    {{ return({"relations": [target_relation]}) }}
{% endmaterialization %}

{#- A model's folder in S3: s3://<curated>/<folder>/lake/<model> for a source in models/<folder>/;
    s3://<curated>/data-platforms/duckdb_lake/tpch/sf<scale>/lake/<model> for the benchmark's. -#}
{% macro duckdb_lake_location(relation, folder) -%}
    {%- set root = plat_prefix() if folder == "data-platforms" else folder -%}
    {{- return("s3://" ~ env_var("DATALAB_S3_CURATED_BUCKET", "data-lab-curated") ~ "/" ~ root ~ "/lake/" ~ relation.identifier) -}}
{%- endmacro %}

{#- The year column a partitioned model is split by, on duckdb_lake only (", <year> as <name>"); nothing
    on the other platforms, whose tables keep the same columns as before. -#}
{% macro plat_partition_column(name, column) -%}
    {%- if target.name == "duckdb_lake" -%}
        , cast(year({{ column }}) as integer) as {{ name }}
    {%- endif -%}
{%- endmacro %}

{#- With the var plat_period (yyyy): only that year of a partitioned model ("where <year of column> = <the
    year>"). Nothing without it: the benchmark builds every year in one run, as the other platforms do. -#}
{% macro plat_period_filter(column) -%}
    {%- set period = var("plat_period", none) -%}
    {%- if period -%}
        {%- if not modules.re.fullmatch("[0-9]{4}", period | string) -%}
            {{ exceptions.raise_compiler_error("plat_period must be a year, yyyy, got " ~ period) }}
        {%- endif -%}
        where year({{ column }}) = {{ period }}
    {%- endif -%}
{%- endmacro %}
