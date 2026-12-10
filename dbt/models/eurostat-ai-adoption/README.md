# Eurostat: the European AI adoption gap

Three Eurostat datasets (reuse authorised with acknowledgement: source Eurostat, CC BY 4.0) on how far
AI has spread in Europe, from the EU's ICT usage surveys:

- [`isoc_eb_ai`](https://ec.europa.eu/eurostat/databrowser/view/isoc_eb_ai/default/table): enterprises
  using AI, by size class (2021, 2023, 2024, 2025)
- [`isoc_eb_ain2`](https://ec.europa.eu/eurostat/databrowser/view/isoc_eb_ain2/default/table): the same
  by NACE Rev. 2 sector, enterprises with 10+ persons employed
- [`isoc_ai_iaiu`](https://ec.europa.eu/eurostat/databrowser/view/isoc_ai_iaiu/default/table):
  individuals (16-74) using generative AI tools, by age, sex, education, employment... (2025)

Like every source here, it runs in **Dagster** and builds into the **lake** (parquet in S3, a DuckDB catalog of views):

- **Raw cache**: `dbt/scripts/euai_cache_raw.py` copies the datasets (gzipped SDMX-CSV, as the API
  serves them) and the code lists that label them to `s3://data-lab-raw/eurostat-ai-adoption/<snapshot>/`.
  Eurostat replaces its datasets in place, so a snapshot is named by the date it was taken.
- **Lake**: on `--target prod` (`dbt/profiles.yml`) every model is parquet in
  `s3://data-lab-curated/eurostat-ai-adoption/lake/<model>/` and a view over it in schema `euai` of the data lab's
  one lake catalog, a DuckDB file of views at `s3://data-lab-curated/catalog/lake.duckdb`
  (`dbt/macros/duckdb_lake.sql`, `dagster/data_lab_dagster/lake.py`). On the default `dev` target the
  same models build in memory and nothing but the raw files is read from S3.
- **sources → calc → mart**: sources type the files as published; calc stacks the two enterprise
  datasets (they overlap on all sectors × 10+ employees, with equal values), names the countries and
  marks the EU's 27 members, and shortens the labels.
- **Curated parquet**: each mart is copied to `s3://data-lab-curated/eurostat-ai-adoption/mart/<name>.parquet`,
  one file per mart at a fixed path (the static-html page reads these), by the dbt macro `export_marts`
  (`dbt/macros/export_mart_parquet.sql`) after the build. Not a post-hook: Dagster runs it as its own step.
- **Dagster** (`dagster/data_lab_dagster/pipeline.py`, [dagster/README.md](../../../dagster/README.md)):
  `eurostat_ai_adoption_job` runs the cache script (asset `euai_raw`, keyed like the dbt source),
  `dbt build --target prod` with the run's date as `euai_snapshot`, the export (assets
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
# from the repo root: the bucket credentials come from .env
set -a; source .env; set +a

# build in memory from the snapshot named by euai_snapshot in dbt/dbt_project.yml
cd dbt && uv run dbt build --select eurostat-ai-adoption

# build into the lake, as the Dagster job does (it pulls the catalog first and pushes it after:
# dagster/data_lab_dagster/lake.py; by hand the views go to a local dbt/target/lake.duckdb only)
cd dbt && uv run dbt build --select eurostat-ai-adoption --target prod
# then copy the marts to parquet (all, or some: --args '{folder: eurostat-ai-adoption, marts: [sectors]}')
cd dbt && uv run dbt run-operation export_marts --target prod --args '{folder: eurostat-ai-adoption}'

# cache a snapshot by hand (default: today, UTC; a cached snapshot is kept)
uv run python dbt/scripts/euai_cache_raw.py

# refresh the static-html page's JSON in R2 (the site shows it after its next deploy)
cd bi/static-html && npm run sources -- eurostat-ai-adoption
uv run python bi/static-html/scripts/publish_data.py eurostat-ai-adoption

# the whole pipeline in Dagster: see dagster/README.md
```

Query the lake from any DuckDB (2.0 or newer) with the buckets' S3 secret: `attach
's3://data-lab-curated/catalog/lake.duckdb' as lake (read_only)`, then `select * from lake.<schema>.<model>`.
Each build replaces a model's file: there is no time travel.
