# Our World in Data: energy

[Our World in Data's energy dataset](https://github.com/owid/energy-data) (CC BY 4.0, © Our World in
Data), with each country's continent from
[OWID's region list](https://ourworldindata.org/grapher/continents-according-to-our-world-in-data), for
the electricity transition page (`/energy/electricity-transition/`, `bi/static-html/sources/energy/`).

- **Raw cache**: `dbt/scripts/energy_cache_raw.py` copies `owid-energy-data.csv` (all countries,
  regions and ~130 columns) and `continents.csv` to `s3://data-lab-raw/owid-energy/<snapshot>/`. OWID
  replaces both in place, so a snapshot is named by the date it was taken, and `energy_snapshot` in
  `dbt_project.yml` picks one.
- **sources → mart**: sources type the columns the mart uses; `energy_mart_country_year` keeps
  countries plus `World` from 1985, with their continent (the same table as
  `lab-input/energy/owid_energy.csv` in R2, which the Evidence, marimo and Observable versions of the page
  read; see `bi/publish_input.py`). The page's own SQL derives the rest
  (the latest complete year, electricity by source). The mart is copied to
  `s3://data-lab-curated/owid-energy/mart/country_year.parquet` by the pipeline's curated step.
- **Pipeline**: Dagster's `owid_energy_job` ([dagster/README.md](../../../dagster/README.md)) runs it
  all: the raw cache, `dbt build --target prod` into schema `energy` of the lake (parquet in S3, views in its DuckDB catalog), the
  curated parquet, then the page's JSON, published to R2. On the default `dev` target the models build
  in memory, so nothing is written to S3.

Units: electricity in TWh, `primary_energy_consumption` in TWh, `energy_per_capita` in kWh per person,
`low_carbon_share_elec` in %, `carbon_intensity_elec` in gCO₂ per kWh, `gdp` in international $
(2011 prices). The latest year is incomplete (fewer countries report).

```sh
# from the repo root: the bucket credentials come from .env
set -a; source .env; set +a

# build in memory from the snapshot named by energy_snapshot in dbt/dbt_project.yml
cd dbt && uv run dbt build --select owid-energy

# new snapshot: cache today's files, then set energy_snapshot to its date (or run the Dagster job)
uv run python dbt/scripts/energy_cache_raw.py

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run dbt build --select owid-energy --target prod
cd dbt && uv run dbt run-operation export_marts --target prod --args '{folder: owid-energy}'
cd bi/static-html && npm run sources -- energy
uv run python bi/static-html/scripts/publish_data.py energy
```
