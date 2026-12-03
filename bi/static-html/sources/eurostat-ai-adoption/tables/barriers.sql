-- The dbt mart euai_mart_barriers (dbt/models/eurostat-ai-adoption/mart/).
SELECT * FROM read_parquet('s3://data-lab/eurostat-ai-adoption/mart/barriers.parquet')
