# Epoch AI: AI data centers

[Epoch AI's AI data centers](https://epoch.ai/data/ai-data-centers) dataset (CC BY 4.0: Epoch AI, 'AI data
centers', epoch.ai): about 100 of the largest AI data centers, each with a dated timeline of IT power,
H100 equivalents and cost, built from satellite imagery, permits and company statements. The timelines
run past today into announced plans.

- **Raw cache**: `dbt/scripts/aidc_cache_raw.py` copies the "All datasets" ZIP, and each file in it, to
  `s3://data-lab-raw/epoch-ai-data-centers/<snapshot>/`. Epoch replaces its files in place with no versions, so
  a snapshot is named by the date it was taken, and `aidc_snapshot` in `dbt_project.yml` picks one.
- **The snapshot date is "today"**: timeline rows after it are `is_planned`; the row in force on it gives
  each site's `current_*` figures, which a test checks against Epoch's own "current" columns.
- **sources → calc → mart**: sources keep the files as published (snake_case, confidence tags such as
  `#likely` split off); calc turns each timeline into steps and samples them at month ends; the marts are copied to
  `s3://data-lab-curated/epoch-ai-data-centers/mart/<name>.parquet` by the pipeline's curated step.
- **Pipeline**: Dagster's `epoch_ai_data_centers_job` ([dagster/README.md](../../../dagster/README.md)) runs it all:
  the raw cache, `dbt build --target lake` into schema `aidc` of the DuckLake `lake` (where the tables
  can be queried), the curated parquet, then the page's JSON (`bi/static-html/sources/epoch-ai-data-centers/`), published
  to R2. On the default `dev` target the models build in memory, so nothing needs Neon.

| Mart | Grain |
|---|---|
| `data_centers` | site: owner, users, project, country, current and last planned figures, H100e rank and share |
| `capacity_monthly` | month end × country × chip owner: sites powered, IT and facility MW, H100e, capex, opex |
| `chips_monthly` | month end × chip type: units (and the disclosed part), H100e |
| `timelines` | site × dated row: status text and figures, for a per-site view |

Read the figures with Epoch's caveats: IT power excludes cooling, H100e is theoretical 8-bit peak,
costs are 2025 USD from a cost-per-watt model, and Epoch puts 80% of power estimates within 1.4x. The
dataset covers an estimated ~46% of the world's AI compute, mostly in the US, so the monthly totals
are of these sites, not the world, and planned months only grow sites already in the data.

```sh
# build only these models (from the repo root; the S3 credentials come from .env)
set -a; source .env; set +a
cd dbt && uv run --group dbt dbt build --select epoch-ai-data-centers

# new snapshot: cache today's download, then set aidc_snapshot in dbt/dbt_project.yml to its date
uv run --group dbt python dbt/scripts/aidc_cache_raw.py
cd dbt && uv run --group dbt dbt build --select epoch-ai-data-centers

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run --group dbt dbt build --select epoch-ai-data-centers --target lake
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: epoch-ai-data-centers}'
cd bi/static-html && npm run sources -- epoch-ai-data-centers
uv run --group dbt python bi/static-html/scripts/publish_data.py epoch-ai-data-centers
```
