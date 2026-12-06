# Eurostat: energy (the EU energy report)

The data of the EU energy report (`/energy/eurostat/`, `bi/static-html/sources/eurostat/`): 32 Eurostat
energy datasets, the code lists that label them and Eurostat's table of contents (reuse authorised
with acknowledgement: source Eurostat, CC BY 4.0).

- **Raw cache**: `dbt/scripts/euen_cache_raw.py` copies what the page reads from Eurostat's API, as
  served, to `s3://data-lab-raw/eurostat-energy/<snapshot>/`: each dataset's series the page uses
  (SDMX-CSV, `<table>.csv`; the URL's key selects them), the code lists (`codelists/<LIST>.tsv`) and the
  table of contents (`toc.txt`). Eurostat replaces its datasets in place, so a snapshot is named by the
  date it was taken, and `euen_snapshot` in `dbt_project.yml` picks one.
- **mart**: one model per table the page reads (`euen_mart_<table>`), typed from the cache: the SQL
  the page used to run against the live API, now reading the raw files (`sources/_euen_sources.yml`).
  The page's own SQL (`connection.sql`: the shared views `bal`, `ren`, ...; the queries per section)
  shapes them for the charts. Each mart is copied to
  `s3://data-lab-curated/eurostat-energy/mart/<table>.parquet` by the pipeline's curated step.
- **Pipeline**: Dagster's `eurostat_energy_job` ([dagster/README.md](../../../dagster/README.md)) runs
  it all: the raw cache, `dbt build --target lake` into schema `euen` of the DuckLake `lake`, the
  curated parquet, then the page's JSON, published to R2. On the default `dev` target the models build
  in memory, so nothing needs Neon.

To add a series to the page: add it to the dataset's URL in `FILES` of the cache script (or a new
dataset: its URL, a source table in `sources/_euen_sources.yml` and a mart), take a new snapshot, and
query the mart in the page's SQL.

```sh
# from the repo root: the bucket and Neon credentials come from .env
set -a; source .env; set +a

# build in memory (no Neon) from the snapshot named by euen_snapshot in dbt/dbt_project.yml
cd dbt && uv run --group dbt dbt build --select eurostat-energy

# new snapshot: cache today's responses, then set euen_snapshot to its date (or run the Dagster job)
uv run --group dbt python dbt/scripts/euen_cache_raw.py

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run --group dbt dbt build --select eurostat-energy --target lake
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: eurostat-energy}'
cd bi/static-html && npm run sources -- eurostat
uv run --group dbt python bi/static-html/scripts/publish_data.py eurostat
```
