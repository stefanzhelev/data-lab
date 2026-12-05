-- The dbt mart aei_mart_subregion_usage (dbt/models/anthropic-economic-index/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/anthropic-economic-index/mart/subregion_usage.parquet')
