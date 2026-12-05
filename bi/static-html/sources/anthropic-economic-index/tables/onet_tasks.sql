-- The dbt mart aei_mart_onet_tasks (dbt/models/anthropic-economic-index/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/anthropic-economic-index/mart/onet_tasks.parquet')
