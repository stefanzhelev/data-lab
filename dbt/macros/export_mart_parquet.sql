{#- Post-hook for a pipeline's marts: copy the table just built to the pipeline's folder in the Hugging
    Face S3 bucket as s3://<hf_bucket>/<folder>/mart/<model name without its prefix>.parquet, e.g.
    aei_mart_global_trends -> s3://data-lab/anthropic-economic-index/mart/global_trends.parquet -#}
{% macro export_mart_parquet(folder, model_prefix) %}
copy (select * from {{ this }})
to 's3://{{ var("hf_bucket") }}/{{ folder }}/mart/{{ this.identifier | replace(model_prefix, "") }}.parquet'
(format parquet, compression zstd)
{% endmacro %}
