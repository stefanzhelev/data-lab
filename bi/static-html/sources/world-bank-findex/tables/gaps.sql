-- The dbt mart findex_mart_gaps (dbt/models/world-bank-findex/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/world-bank-findex/mart/gaps.parquet')
