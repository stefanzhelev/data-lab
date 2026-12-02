-- The dbt mart aei_mart_country_usage (dbt/models/anthropic-economic-index/mart/).
SELECT * FROM read_parquet('s3://data-lab/anthropic-economic-index/mart/country_usage.parquet')
