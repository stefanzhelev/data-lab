-- The dbt mart fas_mart_metrics (dbt/models/imf-financial-access/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/imf-financial-access/mart/metrics.parquet')
