-- The dbt mart aidc_mart_data_centers (dbt/models/epoch-ai-data-centers/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/epoch-ai-data-centers/mart/data_centers.parquet')
