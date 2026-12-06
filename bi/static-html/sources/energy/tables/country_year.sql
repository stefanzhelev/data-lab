-- The dbt mart energy_mart_country_year (dbt/models/owid-energy/mart/).
SELECT * FROM read_parquet('s3://data-lab-curated/owid-energy/mart/country_year.parquet')
