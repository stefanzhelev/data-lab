-- The dbt mart euai_mart_technologies (dbt/models/eurostat-ai-adoption/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/eurostat-ai-adoption/mart/technologies.parquet')
