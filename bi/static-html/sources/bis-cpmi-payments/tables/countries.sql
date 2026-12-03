-- The dbt mart cpmi_mart_countries (dbt/models/bis-cpmi-payments/mart/).
SELECT * FROM read_parquet('s3://data-lab/bis-cpmi-payments/mart/countries.parquet')
