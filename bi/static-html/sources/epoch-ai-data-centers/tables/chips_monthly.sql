-- The dbt mart aidc_mart_chips_monthly (dbt/models/epoch-ai-data-centers/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/epoch-ai-data-centers/mart/chips_monthly.parquet')
