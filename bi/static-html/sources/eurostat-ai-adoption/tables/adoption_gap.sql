-- The dbt mart euai_mart_adoption_gap (dbt/models/eurostat-ai-adoption/mart/).
SELECT * FROM read_parquet('s3://data-lab/eurostat-ai-adoption/mart/adoption_gap.parquet')
