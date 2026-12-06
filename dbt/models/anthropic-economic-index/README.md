# Anthropic Economic Index

The pipeline runs in **Dagster** and builds into a **DuckLake**, like the Eurostat AI adoption one:

- **Raw cache**: `dbt/scripts/aei_cache_raw.py` copies the release files from the Hugging Face dataset
  `Anthropic/EconomicIndex`, byte for byte, at the commit pinned as `aei_commit` in `dbt/dbt_project.yml`
  to `s3://data-lab-raw/anthropic-economic-index/<commit>/`. A commit's files never change, so files
  already cached are skipped.
- **DuckLake**: on `--target lake` (`dbt/profiles.yml`) every model is a table in schema `aei` of the data lab's one
  DuckLake, `lake` (catalog in the Neon Postgres database `ducklake`, Postgres schema `lake`), with its
  data files under `s3://data-lab-curated/lake/aei/`. On the default `dev` target the same models
  build in memory, so nothing needs Neon.
- **Curated parquet**: each mart is copied to `s3://data-lab-curated/anthropic-economic-index/mart/<name>.parquet`,
  readable without DuckLake (the static-html page reads these), by the dbt macro `export_marts`
  (`dbt/macros/export_mart_parquet.sql`) after the build. Not a post-hook: Dagster runs it as its own step.
- **Dagster** (`dagster/data_lab_dagster/pipeline.py`, [dagster/README.md](../../../dagster/README.md)):
  `anthropic_economic_index_job` runs the cache script (asset `aei_raw`, keyed like the dbt source),
  `dbt build --target lake`, the export (assets `aei_curated/<name>`, one per file, which can be
  materialized one at a time), then the page's JSON (`static_html/anthropic-economic-index`), published
  to R2. On GitHub: Actions → Dagster → Run workflow.

```sh
# from the repo root: the bucket and Neon credentials come from .env
set -a; source .env; set +a

# build in memory (no Neon)
cd dbt && uv run --group dbt dbt build --select anthropic-economic-index

# rebuild one model and everything downstream of it (the leading + also builds its parents, since the
# default in-memory database starts empty on every command)
cd dbt && uv run --group dbt dbt build --select +aei_calc_onet_tasks+

# build into the DuckLake, as the Dagster job does
cd dbt && uv run --group dbt dbt build --select anthropic-economic-index --target lake

# new release: update aei_commit in dbt/dbt_project.yml (and FILES in dbt/scripts/aei_cache_raw.py and
# the sources if files were added or moved), then run the job (dagster/README.md), or by hand:
uv run --group dbt python dbt/scripts/aei_cache_raw.py
cd dbt && uv run --group dbt dbt build --select anthropic-economic-index --target lake
# then copy the marts to parquet (all, or some: --args '{folder: anthropic-economic-index, marts: [global_trends]}')
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: anthropic-economic-index}'

# refresh the static-html page's JSON in R2 (the site shows it after its next deploy)
cd bi/static-html && npm run sources -- anthropic-economic-index
uv run --group dbt python bi/static-html/scripts/publish_data.py anthropic-economic-index
```

Each build adds DuckLake snapshots and leaves the replaced tables' files in place, so time travel
works (`select * from lake.aei.aei_mart_global_trends at (version => 3)`). To reclaim the space,
attach the lake and run `call ducklake_expire_snapshots('lake', older_than => now() - interval 30 days)`
and then `call ducklake_cleanup_old_files('lake', cleanup_all => true)` (this covers every schema in the lake).
