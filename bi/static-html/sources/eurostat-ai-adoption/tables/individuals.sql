-- The dbt mart euai_mart_individuals (dbt/models/eurostat-ai-adoption/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/eurostat-ai-adoption/mart/individuals.parquet')
