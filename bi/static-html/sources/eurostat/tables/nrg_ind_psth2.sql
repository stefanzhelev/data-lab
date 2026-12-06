-- The dbt mart euen_mart_nrg_ind_psth2 (dbt/models/eurostat-energy/mart/), from the raw cache of the Eurostat API.
SELECT * FROM read_parquet('s3://data-lab-curated/eurostat-energy/mart/nrg_ind_psth2.parquet')
