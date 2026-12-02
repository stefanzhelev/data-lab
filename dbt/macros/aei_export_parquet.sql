{#- Post-hook for the Anthropic Economic Index marts: copy the table just built to the HF S3 bucket as
    s3://<aei_bucket>/mart/<model name without aei_mart_>.parquet -#}
{% macro aei_export_parquet() %}
copy (select * from {{ this }})
to 's3://{{ var("aei_bucket") }}/mart/{{ this.identifier | replace("aei_mart_", "") }}.parquet'
(format parquet, compression zstd)
{% endmacro %}
