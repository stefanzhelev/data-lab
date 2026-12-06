-- The dbt mart euen_mart_nrg_bal_s (dbt/models/eurostat-energy/mart/), from the raw cache of the Eurostat API.
SELECT * FROM read_parquet('s3://data-lab-curated/eurostat-energy/mart/nrg_bal_s.parquet')
