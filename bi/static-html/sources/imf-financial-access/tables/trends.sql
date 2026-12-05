-- The dbt mart fas_mart_trends (dbt/models/imf-financial-access/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/imf-financial-access/mart/trends.parquet')
