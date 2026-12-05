-- The dbt mart findex_mart_indicators (dbt/models/world-bank-findex/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/world-bank-findex/mart/indicators.parquet')
