# Dagster

One Dagster setup, run from your laptop and from GitHub Actions, both writing to the same
external services:

- **Neon Postgres**: run history, event logs, schedules (`storage:` in `dagster_home/dagster.yaml`)
- **Hugging Face S3 bucket**: each step's stdout/stderr under `logs/` (`compute_logs:`)

Jobs (`data_lab_dagster/definitions.py`):

- `smoke_job`: one op that logs a message and prints to stdout and stderr
- `dbt_job`: `dbt build` of the project in `../dbt` (two DuckDB models and their tests), as assets
- `eurostat_ai_adoption_job` (`data_lab_dagster/eurostat_ai_adoption.py`): caches Eurostat's AI
  adoption datasets in `s3://data-lab/eurostat-ai-adoption/raw/<run date>/`, then builds
  `dbt/models/eurostat-ai-adoption/` with `--target lake` into a DuckLake (catalog in the Neon database
  `ducklake`, data in the bucket) and copies the marts to parquet; see
  [its README](../dbt/models/eurostat-ai-adoption/README.md)

## Local run

```sh
source .venv/bin/activate
uv sync --group dagster                  # once
cp dagster/.env.example dagster/.env     # then fill in the placeholders
set -a; source .env; source dagster/.env; set +a   # .env: HF_S3_* and NEON_DAGSTER_* for eurostat_ai_adoption_job
export DAGSTER_HOME=$PWD/dagster/dagster_home AWS_CONFIG_FILE=$PWD/dagster/aws_config

(cd dbt && dbt parse --profiles-dir .)   # the manifest dbt_job loads
cd dagster
dagster job execute -m data_lab_dagster.definitions -j smoke_job
dagster job execute -m data_lab_dagster.definitions -j dbt_job
dagster job execute -m data_lab_dagster.definitions -j eurostat_ai_adoption_job
dagster dev -m data_lab_dagster.definitions   # UI at http://localhost:3000, history from Neon
```

Run the commands from `dagster/`, not the repo root, so the `dagster/` and `dbt/` folders aren't
picked up as Python packages named `dagster` and `dbt`.

The first run against an empty database creates Dagster's tables. If the schema is ever behind
the installed Dagster version, run `dagster instance migrate`.

## GitHub Actions

Add these repository secrets, then run **Actions → Dagster → Run workflow**
(`.github/workflows/dagster.yml`):

| Secret | Value |
| --- | --- |
| `DAGSTER_PG_USERNAME`, `DAGSTER_PG_PASSWORD`, `DAGSTER_PG_HOST`, `DAGSTER_PG_DB` | Neon connection (direct host, not `-pooler`) |
| `DAGSTER_S3_BUCKET`, `DAGSTER_S3_ENDPOINT_URL`, `DAGSTER_S3_REGION` | HF bucket |
| `DAGSTER_S3_ACCESS_KEY_ID`, `DAGSTER_S3_SECRET_ACCESS_KEY` | HF S3 keys (become `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY`) |

`eurostat_ai_adoption_job` uses the same secrets: the workflow passes them on as the `HF_S3_*` and
`NEON_DAGSTER_*` variables dbt and the cache script read (the DuckLake catalog is the database `ducklake`
on the same Neon server).

The runner is temporary: the run stays in Neon and the logs stay in the bucket.

## What to check

1. Both runs (laptop and Actions) show up in `dagster dev` locally, since it reads the same Neon history.
2. Opening a step's stdout/stderr in the UI loads it from the bucket; the files are at
   `logs/storage/<run_id>/compute_logs/<step key>.out` / `.err`.
