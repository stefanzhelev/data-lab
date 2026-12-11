# Dagster

One Dagster setup, run from your laptop and from GitHub Actions, both writing to the same
external services:

- **Neon Postgres**: run history, event logs, schedules (`storage:` in `dagster_home/dagster.yaml`)
- **Hugging Face S3 logs bucket** (`DAGSTER_S3_BUCKET`): each step's stdout/stderr under `logs/` (`compute_logs:`)

Jobs (`data_lab_dagster/definitions.py`):

- `smoke_job`: one op that logs a message and prints to stdout and stderr
- `dbt_job`: `dbt build` of the two smoke-test models in `../dbt` and their tests, as assets (group `smoke`)
- one `<group>_job` per data source, all built by `data_lab_dagster/pipeline.py` from the list `SOURCES`

| Job | dbt models | Page data (`bi/static-html/sources/`) |
| --- | --- | --- |
| `anthropic_economic_index_job` | `anthropic-economic-index/` (`aei`) | `anthropic-economic-index/` |
| `bis_cpmi_payments_job` | `bis-cpmi-payments/` (`cpmi`) | `bis-cpmi-payments/` |
| `epoch_ai_data_centers_job` | `epoch-ai-data-centers/` (`aidc`) | `epoch-ai-data-centers/` |
| `eurostat_ai_adoption_job` | `eurostat-ai-adoption/` (`euai`) | `eurostat-ai-adoption/` |
| `eurostat_energy_job` | `eurostat-energy/` (`euen`) | `eurostat/` (the EU energy report) |
| `imf_financial_access_job` | `imf-financial-access/` (`fas`) | `imf-financial-access/` |
| `owid_energy_job` | `owid-energy/` (`energy`) | `energy/` (electricity transition) |
| `world_bank_findex_job` | `world-bank-findex/` (`findex`) | `world-bank-findex/` |

Every source goes through the same four layers, one asset group per source in the lineage:

1. **raw** (`<prefix>_raw/<table>`): `dbt/scripts/<prefix>_cache_raw.py` copies the source's files,
   byte for byte, to `s3://data-lab-raw/<folder>/<snapshot>/` (the Anthropic Economic Index: `<commit>/`,
   pinned as `aei_commit` in `dbt/dbt_project.yml`). Once a file is there, everything after it can be
   replayed from it.
2. **lake** (`<prefix>/<model>`): `dbt build --target prod` of `dbt/models/<folder>/`: each model is
   parquet in `s3://data-lab-curated/<folder>/lake/<model>/` and a view over it in schema `<prefix>` of
   the data lab's one lake catalog, a DuckDB file of views only at `s3://data-lab-curated/catalog/lake.duckdb`
   (`dbt/macros/duckdb_lake.sql`, `data_lab_dagster/lake.py`). The step pulls the catalog, drops the
   source's schema from it, builds, and pushes it back after a passing build: that upload is the commit.
   It is the design the data platforms benchmark measured as `duckdb_lake`, without its year partitions
   (the sources are megabytes). Query it from any DuckDB (2.0 or newer) with the buckets' S3 secret:
   `attach 's3://data-lab-curated/catalog/lake.duckdb' as lake (read_only)`, then
   `select * from lake.<prefix>.<model>`.
3. **curated** (`<prefix>_curated/<mart>`): each mart copied to
   `s3://data-lab-curated/<folder>/mart/<mart>.parquet`, one file at a fixed path
   (`data_lab_dagster/curated.py`, the dbt macro `export_marts` run with `dbt run-operation`). Each file
   is its own asset, so one can be rewritten alone.
4. **page data** (`static_html/<pages>`): `npm run sources -- <pages>` turns the parquet into the JSON
   the static-html pages draw and `bi/static-html/scripts/publish_data.py` replaces `lab-data/<pages>/`
   in the R2 bucket behind data.stefanzhelev.com with it. The site shows it after its next deploy
   (`npm run deploy` in `bi/static-html`, by hand; no job deploys).

**Data Observability And Catalog page**: `data_lab_dagster/observability.py` (`npm run observability` at the repo root)
exports the asset graph and, from the instance, each asset's last materialization, its checks and the latest runs, as
JSON for the static-html page `/data-stack/data-observability-and-catalog/`; `--no-instance` exports the graph alone. Publish it with
`npm run publish -- data-observability`. It is a snapshot: run it after the jobs you want it to show.

A step that fails stops its own source's run only. The other sources, and the site, keep that
source's last good files at every layer, so a deploy never waits for, or is blocked by, a failed
refresh.

**Snapshots**: a source with a `<prefix>_snapshot` var in `dbt/dbt_project.yml` is replaced in place
upstream, so its raw cache is keyed by date: the day the run was created (UTC), or the run's
`snapshot` tag (`--tags '{"snapshot": "2026-12-05"}'`) to rebuild from one already cached.

**A new source**: models in `dbt/models/<folder>/` (prefix and schema `<prefix>`, sources named
`<prefix>_raw`, marts in `mart/`), its schema and group in `dbt/dbt_project.yml`, a
`dbt/scripts/<prefix>_cache_raw.py`, its page SQL in `bi/static-html/sources/`, and a `Source(...)`
line in `definitions.py`.

## Local run

```sh
source .venv/bin/activate
uv sync                                  # once
cp .env.example .env                     # then fill in the placeholders (DAGSTER_* and the rest)
direnv allow dagster                     # once: in dagster/, direnv loads .env and dagster/.envrc

(cd bi/static-html && npm ci)             # once: Node packages for the page-data step
(cd dbt && dbt parse --profiles-dir .)   # the manifest the jobs load
cd dagster
dagster job execute -m data_lab_dagster.definitions -j smoke_job
dagster job execute -m data_lab_dagster.definitions -j dbt_job
dagster job execute -m data_lab_dagster.definitions -j owid_energy_job
dagster job execute -m data_lab_dagster.definitions -j eurostat_ai_adoption_job --tags '{"snapshot": "2026-12-05"}'
dagster dev -m data_lab_dagster.definitions   # UI at http://localhost:3000, history from Neon
```

`dagster/.envrc` sets `DAGSTER_HOME`, `AWS_CONFIG_FILE` and the `AWS_*` keys for the logs bucket
whenever you are in `dagster/` (without direnv, export them yourself as that file does). Without `DAGSTER_HOME`,
`dagster dev` keeps runs in a throwaway `.tmp_dagster_home_*` folder, so they are gone after a restart.

Run the commands from `dagster/`, not the repo root, so the `dagster/` and `dbt/` folders aren't
picked up as Python packages named `dagster` and `dbt`.

The first run against an empty database creates Dagster's tables. If the schema is ever behind
the installed Dagster version, run `dagster instance migrate`.

## GitHub Actions

Add these repository secrets, one per variable in `.env.example` and named the same, then run
**Actions → Dagster → Run workflow** (`.github/workflows/dagster.yml`):

| Secrets | Value |
| --- | --- |
| `DAGSTER_DB_HOST`, `DAGSTER_DB_NAME`, `DAGSTER_DB_USERNAME`, `DAGSTER_DB_PASSWORD` | Neon connection for Dagster's storage (direct host, not `-pooler`) |
| `DAGSTER_S3_BUCKET`, `DAGSTER_S3_ENDPOINT`, `DAGSTER_S3_REGION` | HF logs bucket |
| `DAGSTER_S3_ACCESS_KEY`, `DAGSTER_S3_SECRET_ACCESS_KEY` | HF S3 keys for the logs (the workflow passes them on as `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`) |
| `DATALAB_S3_ENDPOINT`, `DATALAB_S3_REGION`, `DATALAB_S3_ACCESS_KEY`, `DATALAB_S3_SECRET_ACCESS_KEY` | HF S3 endpoint and keys for the data buckets |
| `DATALAB_S3_RAW_BUCKET`, `DATALAB_S3_CURATED_BUCKET` | `data-lab-raw`, `data-lab-curated` |
| `CLOUDFLARE_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | R2, for the page-data step (the R2 token `infra/` creates, as in `.env`) |

The workflow takes the job and, optionally, a snapshot date. The `DATALAB_S3_*`, `CLOUDFLARE_ACCOUNT_ID`
and `R2_*` secrets are only read by the source pipelines. They may hold the same keys as the `DAGSTER_*`
ones; they're separate so either can change alone. Runs of the workflow queue one behind another
(`concurrency`), so two source pipelines never push the lake's catalog at once; a newer run waiting
replaces an older one waiting. (`DUCKLAKE_DB_*` is now read only by the data platforms benchmark's
DuckLake platforms, in its own workflow.)

The runner is temporary: the run stays in Neon and the logs stay in the bucket.

## What to check

1. Both runs (laptop and Actions) show up in `dagster dev` locally, since it reads the same Neon history.
2. Opening a step's stdout/stderr in the UI loads it from the bucket; the files are at
   `logs/storage/<run_id>/compute_logs/<step key>.out` / `.err`.
