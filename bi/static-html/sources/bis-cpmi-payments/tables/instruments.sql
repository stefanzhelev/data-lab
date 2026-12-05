-- The dbt mart cpmi_mart_instruments (dbt/models/bis-cpmi-payments/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/bis-cpmi-payments/mart/instruments.parquet')
