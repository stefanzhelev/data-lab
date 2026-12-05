-- The dbt mart aei_mart_global_trends (dbt/models/anthropic-economic-index/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/anthropic-economic-index/mart/global_trends.parquet')
