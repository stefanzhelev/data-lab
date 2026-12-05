# Dagster

One Dagster setup, run from your laptop and from GitHub Actions, both writing to the same
external services:

- **Neon Postgres**: run history, event logs, schedules (`storage:` in `dagster_home/dagster.yaml`)
- **Hugging Face S3 logs bucket** (`DAGSTER_S3_BUCKET`): each step's stdout/stderr under `logs/` (`compute_logs:`)

Jobs (`data_lab_dagster/definitions.py`):

- `smoke_job`: one op that logs a message and prints to stdout and stderr
- `dbt_job`: `dbt build` of the project in `../dbt` (two DuckDB models and their tests), as assets
- `eurostat_ai_adoption_job` (`data_lab_dagster/eurostat_ai_adoption.py`): caches Eurostat's AI
  adoption datasets in `s3://data-lab-raw/eurostat-ai-adoption/<run date>/`, then builds
  `dbt/models/eurostat-ai-adoption/` with `--target lake` into a DuckLake (catalog in the Neon database
  `ducklake`, data in `s3://data-lab-curated/eurostat-ai-adoption/`) and copies the marts to parquet
  under `s3://data-lab-curated/eurostat-ai-adoption/mart/`; see
  [its README](../dbt/models/eurostat-ai-adoption/README.md)

## Local run

```sh
source .venv/bin/activate
uv sync --group dagster                  # once
cp .env.example .env                     # then fill in the placeholders (DAGSTER_* and the rest)
direnv allow dagster                     # once: in dagster/, direnv loads .env and dagster/.envrc

(cd dbt && dbt parse --profiles-dir .)   # the manifest dbt_job loads
cd dagster
dagster job execute -m data_lab_dagster.definitions -j smoke_job
dagster job execute -m data_lab_dagster.definitions -j dbt_job
dagster job execute -m data_lab_dagster.definitions -j eurostat_ai_adoption_job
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
| `DUCKLAKE_DB_HOST`, `DUCKLAKE_DB_NAME`, `DUCKLAKE_DB_USERNAME`, `DUCKLAKE_DB_PASSWORD` | Neon connection for the DuckLake catalog (database `ducklake`) |

The `DATALAB_S3_*` and `DUCKLAKE_DB_*` secrets are only read by `eurostat_ai_adoption_job`. They may
hold the same keys and Neon user as the `DAGSTER_*` ones; they're separate so either can change alone.

The runner is temporary: the run stays in Neon and the logs stay in the bucket.

## What to check

1. Both runs (laptop and Actions) show up in `dagster dev` locally, since it reads the same Neon history.
2. Opening a step's stdout/stderr in the UI loads it from the bucket; the files are at
   `logs/storage/<run_id>/compute_logs/<step key>.out` / `.err`.
