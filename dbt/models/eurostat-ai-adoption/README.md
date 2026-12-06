# Eurostat: the European AI adoption gap

Three Eurostat datasets (reuse authorised with acknowledgement: source Eurostat, CC BY 4.0) on how far
AI has spread in Europe, from the EU's ICT usage surveys:

- [`isoc_eb_ai`](https://ec.europa.eu/eurostat/databrowser/view/isoc_eb_ai/default/table): enterprises
  using AI, by size class (2021, 2023, 2024, 2025)
- [`isoc_eb_ain2`](https://ec.europa.eu/eurostat/databrowser/view/isoc_eb_ain2/default/table): the same
  by NACE Rev. 2 sector, enterprises with 10+ persons employed
- [`isoc_ai_iaiu`](https://ec.europa.eu/eurostat/databrowser/view/isoc_ai_iaiu/default/table):
  individuals (16-74) using generative AI tools, by age, sex, education, employment... (2025)

Like every source here, it runs in **Dagster** and builds into the **DuckLake**:

- **Raw cache**: `dbt/scripts/euai_cache_raw.py` copies the datasets (gzipped SDMX-CSV, as the API
  serves them) and the code lists that label them to `s3://data-lab-raw/eurostat-ai-adoption/<snapshot>/`.
  Eurostat replaces its datasets in place, so a snapshot is named by the date it was taken.
- **DuckLake**: on `--target lake` (`dbt/profiles.yml`) every model is a table in schema `euai` of the data lab's one
  DuckLake, `lake` (catalog in the Neon Postgres database `ducklake`, Postgres schema `lake`), with its
  data files under `s3://data-lab-curated/lake/euai/`. On the default `dev` target the same models build
  in memory, so nothing needs Neon.
- **sources → calc → mart**: sources type the files as published; calc stacks the two enterprise
  datasets (they overlap on all sectors × 10+ employees, with equal values), names the countries and
  marks the EU's 27 members, and shortens the labels.
- **Curated parquet**: each mart is copied to `s3://data-lab-curated/eurostat-ai-adoption/mart/<name>.parquet`,
  readable without DuckLake (the static-html page reads these), by the dbt macro `export_marts`
  (`dbt/macros/export_mart_parquet.sql`) after the build. Not a post-hook: Dagster runs it as its own step.
- **Dagster** (`dagster/data_lab_dagster/pipeline.py`, [dagster/README.md](../../../dagster/README.md)):
  `eurostat_ai_adoption_job` runs the cache script (asset `euai_raw`, keyed like the dbt source),
  `dbt build --target lake` with the run's date as `euai_snapshot`, the export (assets
  `euai_curated/<name>`, one per file, which can be materialized one at a time), then the page's JSON
  (`static_html/eurostat-ai-adoption`), published to R2. A run tagged `snapshot=YYYY-MM-DD` rebuilds
  an earlier snapshot.

| Mart | Grain |
|---|---|
| `adoption_gap` | country × year: enterprises using AI (all, small, medium, large), large-small gap, gap to the EU and EU rank; individuals using generative AI (and for work) and their gap to the EU |
| `sectors` | country × year × NACE sector: enterprises using AI, and the EU's share in that sector |
| `technologies` | country × year × AI technology (text mining, speech recognition, language generation, image recognition, machine learning, process automation, autonomous machines, media generation) |
| `barriers` | country × year × reason for not using AI, as % of enterprises that considered AI but use none |
| `individuals` | country × year × group of individuals: generative AI use, and for work, private use, education |

Shares are percentages, gaps percentage points. Eurostat withholds some values (confidential or
unreliable): they are left out, not zero. Users and non-users of AI don't add up to 100% (the rest
didn't answer), and the enterprise survey covers firms with 10+ persons employed outside agriculture,
mining and finance.

```sh
# from the repo root: the bucket and Neon credentials come from .env
set -a; source .env; set +a

# build in memory (no Neon) from the snapshot named by euai_snapshot in dbt/dbt_project.yml
cd dbt && uv run --group dbt dbt build --select eurostat-ai-adoption

# build into the DuckLake, as the Dagster job does
cd dbt && uv run --group dbt dbt build --select eurostat-ai-adoption --target lake
# then copy the marts to parquet (all, or some: --args '{folder: eurostat-ai-adoption, marts: [sectors]}')
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: eurostat-ai-adoption}'

# cache a snapshot by hand (default: today, UTC; a cached snapshot is kept)
uv run --group dbt python dbt/scripts/euai_cache_raw.py

# refresh the static-html page's JSON in R2 (the site shows it after its next deploy)
cd bi/static-html && npm run sources -- eurostat-ai-adoption
uv run --group dbt python bi/static-html/scripts/publish_data.py eurostat-ai-adoption

# the whole pipeline in Dagster: see dagster/README.md
```

Each build adds DuckLake snapshots and leaves the replaced tables' files in place, so time travel
works (`select * from lake.euai.euai_mart_adoption_gap at (version => 3)`). To reclaim the space,
attach the lake and run `call ducklake_expire_snapshots('lake', older_than => now() - interval 30 days)`
and then `call ducklake_cleanup_old_files('lake', cleanup_all => true)` (this covers every schema in the lake).
