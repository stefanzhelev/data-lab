# Anthropic Economic Index

The pipeline runs in **Dagster** and builds into the **lake** (parquet in S3, a DuckDB catalog of views), like every source here:

- **Raw cache**: `dbt/scripts/aei_cache_raw.py` copies the release files from the Hugging Face dataset
  `Anthropic/EconomicIndex`, byte for byte, at the commit pinned as `aei_commit` in `dbt/dbt_project.yml`
  to `s3://data-lab-raw/anthropic-economic-index/<commit>/`. A commit's files never change, so files
  already cached are skipped.
- **Lake**: on `--target prod` (`dbt/profiles.yml`) every model is parquet in
  `s3://data-lab-curated/anthropic-economic-index/lake/<model>/` and a view over it in schema `aei` of the data lab's
  one lake catalog, a DuckDB file of views at `s3://data-lab-curated/catalog/lake.duckdb`
  (`dbt/macros/duckdb_lake.sql`, `dagster/data_lab_dagster/lake.py`). On the default `dev` target the
  same models build in memory and nothing but the raw files is read from S3.
- **Curated parquet**: each mart is copied to `s3://data-lab-curated/anthropic-economic-index/mart/<name>.parquet`,
  one file per mart at a fixed path (the static-html page reads these), by the dbt macro `export_marts`
  (`dbt/macros/export_mart_parquet.sql`) after the build. Not a post-hook: Dagster runs it as its own step.
- **Dagster** (`dagster/data_lab_dagster/pipeline.py`, [dagster/README.md](../../../dagster/README.md)):
  `anthropic_economic_index_job` runs the cache script (asset `aei_raw`, keyed like the dbt source),
  `dbt build --target prod`, the export (assets `aei_curated/<name>`, one per file, which can be
  materialized one at a time), then the page's JSON (`static_html/anthropic-economic-index`), published
  to R2. On GitHub: Actions → Dagster → Run workflow.

```sh
# from the repo root: the bucket credentials come from .env
set -a; source .env; set +a

# build in memory
cd dbt && uv run dbt build --select anthropic-economic-index

# rebuild one model and everything downstream of it (the leading + also builds its parents, since the
# default in-memory database starts empty on every command)
cd dbt && uv run dbt build --select +aei_calc_onet_tasks+

# build into the lake, as the Dagster job does (it pulls the catalog first and pushes it after:
# dagster/data_lab_dagster/lake.py; by hand the views go to a local dbt/target/lake.duckdb only)
cd dbt && uv run dbt build --select anthropic-economic-index --target prod

# new release: update aei_commit in dbt/dbt_project.yml (and FILES in dbt/scripts/aei_cache_raw.py and
# the sources if files were added or moved), then run the job (dagster/README.md), or by hand:
uv run python dbt/scripts/aei_cache_raw.py
cd dbt && uv run dbt build --select anthropic-economic-index --target prod
# then copy the marts to parquet (all, or some: --args '{folder: anthropic-economic-index, marts: [global_trends]}')
cd dbt && uv run dbt run-operation export_marts --target prod --args '{folder: anthropic-economic-index}'

# refresh the static-html page's JSON in R2 (the site shows it after its next deploy)
cd bi/static-html && npm run sources -- anthropic-economic-index
uv run python bi/static-html/scripts/publish_data.py anthropic-economic-index
```

Query the lake from any DuckDB (2.0 or newer) with the buckets' S3 secret: `attach
's3://data-lab-curated/catalog/lake.duckdb' as lake (read_only)`, then `select * from lake.<schema>.<model>`.
Each build replaces a model's file: there is no time travel.
