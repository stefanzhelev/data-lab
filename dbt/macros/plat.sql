{#- The data platforms benchmark (models/data-platforms/): what differs between the platforms it compares.
    The models are the same on every platform; the platform is the dbt target:

        dev         DuckDB in memory: nothing persists, the marts leave as parquet
        lake        DuckDB + the data lab's one DuckLake (schema plat: catalog in Neon, data in S3)
        clickhouse  a ClickHouse server started for the run (data-platforms/clickhouse/start.sh)
        snowflake   Snowflake on AWS us-east-1, the region of the Hugging Face buckets
        duckdb_lake DuckDB with parquet in S3 and a DuckDB file of views over it, the lake's catalog (duckdb_lake.sql)

    One platform shares a target: ducklake_iceberg is --target lake with the var plat_platform set to it,
    which builds into its own schema of the DuckLake (plat_iceberg, dbt_project.yml) and its own folders;
    Dagster then publishes those tables as Iceberg (dagster/data_lab_dagster/iceberg.py).

    Every platform reads the same raw files, generated once per scale, and writes its own curated folder:
        raw      s3://<DATALAB_S3_RAW_BUCKET>/data-platforms/_tpch/sf<scale>/<table>.parquet
        curated  s3://<DATALAB_S3_CURATED_BUCKET>/data-platforms/<platform>/tpch/sf<scale>/mart/<mart>.parquet
    (The raw files were copied into each platform's own folder at first; the buckets copy no file over a few GB
    server-side, so from sf100 on every platform reads the one shared copy, as all of them now do.)
    and the scale factor is the var plat_scale (default 1). -#}

{% macro plat_platform() -%}
    {{- return(var("plat_platform", {"dev": "duckdb", "lake": "ducklake", "lake_local": "ducklake_local"}.get(target.name, target.name))) -}}
{%- endmacro %}

{#- The folder, inside either bucket, of this platform and scale. -#}
{% macro plat_prefix() -%}
    {{- return("data-platforms/" ~ plat_platform() ~ "/tpch/sf" ~ var("plat_scale", 1)) -}}
{%- endmacro %}

{#- The shared folder of the raw files at this scale (dagster/data_lab_dagster/platforms.py's shared()). -#}
{% macro plat_raw_prefix() -%}
    {{- return("data-platforms/_tpch/sf" ~ var("plat_scale", 1)) -}}
{%- endmacro %}

{#- A raw table, as something to select from. -#}
{% macro plat_raw(table) -%}
    {{- return(adapter.dispatch("plat_raw")(table)) -}}
{%- endmacro %}

{% macro default__plat_raw(table) -%}
    read_parquet('s3://{{ env_var("DATALAB_S3_RAW_BUCKET", "data-lab-raw") }}/{{ plat_raw_prefix() }}/{{ table }}.parquet')
{%- endmacro %}

{#- The named collection hf_raw (start.sh) holds the endpoint, bucket and keys, so they stay out of the SQL. -#}
{% macro clickhouse__plat_raw(table) -%}
    s3(hf_raw, filename = '{{ plat_raw_prefix() }}/{{ table }}.parquet', format = 'Parquet')
{%- endmacro %}

{#- Snowflake: the raw table the Dagster step loaded with COPY INTO from its internal stage, typed from
    the parquet file's own schema (dagster/data_lab_dagster/snowflake_stage.py). The first runs queried the
    staged files instead, one variant per row; COPY INTO is how Snowflake is meant to be loaded. -#}
{% macro snowflake__plat_raw(table) -%}
    {{ target.database }}.public.raw_{{ table }}
{%- endmacro %}

{#- The first day of a date's month. -#}
{% macro plat_month(column) -%}
    {{- return(adapter.dispatch("plat_month")(column)) -}}
{%- endmacro %}

{% macro default__plat_month(column) -%}
    cast(date_trunc('month', {{ column }}) as date)
{%- endmacro %}

{% macro clickhouse__plat_month(column) -%}
    toStartOfMonth({{ column }})
{%- endmacro %}

{#- Days from one date to another. -#}
{% macro plat_days(from_date, to_date) -%}
    {{- return(adapter.dispatch("plat_days")(from_date, to_date)) -}}
{%- endmacro %}

{% macro default__plat_days(from_date, to_date) -%}
    datediff('day', {{ from_date }}, {{ to_date }})
{%- endmacro %}

{% macro clickhouse__plat_days(from_date, to_date) -%}
    dateDiff('day', {{ from_date }}, {{ to_date }})
{%- endmacro %}

{#- on-run-start: for ducklake_iceberg, no inlining in its DuckLake schema: DuckLake keeps a small table's
    rows in its catalog rather than a file, and Iceberg can only list files. Nothing on the other platforms
    (Snowflake's stages are created by the Dagster step that fills them, dagster/data_lab_dagster/snowflake_stage.py). -#}
{% macro plat_setup() -%}
    {%- if execute and target.name == "lake" and plat_platform() == "ducklake_iceberg" -%}
        {%- do run_query("create schema if not exists lake.plat_iceberg") -%}
        {%- do run_query("call lake.set_option('data_inlining_row_limit', 0, schema => 'plat_iceberg')") -%}
    {%- endif -%}
{%- endmacro %}

{#- on-run-end: the marts of models/data-platforms/mart/ to the platform's curated folder, in the same dbt
    invocation as the build (DuckDB in memory forgets them when it ends), and only when every model and
    test of the benchmark in this invocation passed. Logs one line per file, `plat_export {"mart", "rows",
    "path"}`, which the Dagster step reads. A no-op in runs without the benchmark's models. -#}
{% macro plat_export(results) -%}
    {%- if execute -%}
        {%- set ours = [] -%}
        {%- for r in results if r.node.fqn[1] == "data-platforms" -%}{%- do ours.append(r) -%}{%- endfor -%}
        {%- if ours -%}
            {%- set failed = ours | rejectattr("status", "in", ["success", "pass"]) | list -%}
            {%- if failed -%}
                {%- do log("plat_export: skipped, " ~ failed | length ~ " model(s) or test(s) did not pass", info=True) -%}
            {%- else -%}
                {%- set bucket = env_var("DATALAB_S3_CURATED_BUCKET", "data-lab-curated") -%}
                {%- for r in ours if r.node.resource_type == "model" and r.node.fqn[2] == "mart" -%}
                    {%- set name = r.node.name.split("_mart_", 1)[1] -%}
                    {%- set key = plat_prefix() ~ "/mart/" ~ name ~ ".parquet" -%}
                    {%- set relation = api.Relation.create(database=r.node.database, schema=r.node.schema, identifier=r.node.alias) -%}
                    {%- do run_query(adapter.dispatch("plat_copy_out")(relation, bucket, key)) -%}
                    {%- set rows = run_query("select count(*) from " ~ relation).columns[0].values()[0] | int -%}
                    {#- Snowflake's go to its internal stage; the Dagster step copies them to the bucket. -#}
                    {%- set path = ("@plat_curated/" if target.type == "snowflake" else "s3://" ~ bucket ~ "/") ~ key -%}
                    {%- do log("plat_export " ~ tojson({"mart": name, "rows": rows, "path": path}), info=True) -%}
                {%- endfor -%}
            {%- endif -%}
        {%- endif -%}
    {%- endif -%}
{%- endmacro %}

{% macro default__plat_copy_out(relation, bucket, key) -%}
    copy (select * from {{ relation }}) to 's3://{{ bucket }}/{{ key }}' (format parquet, compression zstd)
{%- endmacro %}

{% macro clickhouse__plat_copy_out(relation, bucket, key) -%}
    insert into function s3(hf_curated, filename = '{{ key }}', format = 'Parquet')
    select * from {{ relation }} settings s3_truncate_on_insert = 1
{%- endmacro %}

{% macro snowflake__plat_copy_out(relation, bucket, key) -%}
    copy into @{{ target.database }}.public.plat_curated/{{ key }} from {{ relation }}
    file_format = (type = parquet) header = true single = true overwrite = true max_file_size = 5000000000
{%- endmacro %}
