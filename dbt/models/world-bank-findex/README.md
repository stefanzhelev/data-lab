# World Bank: Global Findex Database 2025

The World Bank's [Global Findex Database](https://www.worldbank.org/en/publication/globalfindex): a survey
of about 1,000 adults in each of ~140 economies, in rounds (2011, 2014, 2017, 2021, 2024), on how they
hold accounts (at a bank or similar institution, or mobile money), pay and get paid, save, borrow and cope
with emergencies, and, new in the 2025 edition, on phones and the internet. Published by country, by
region and income group, and by population group (women and men, poorest 40% and richest 60%, young and
older, less and more education, in and out of the labour force, rural and urban). Source: World Bank,
The Global Findex Database 2025 ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)).

- **Raw cache**: `dbt/scripts/findex_cache_raw.py` copies the country-level CSV from the
  [download page](https://www.worldbank.org/en/publication/globalfindex/download-data) (~18 MB, gzipped to
  ~4 MB) and the glossary (xlsx, plus a CSV copy the script makes, since DuckDB's `read_xlsx` hangs on an
  `s3://` path) to `s3://data-lab-raw/world-bank-findex/<snapshot>/`. The World Bank can replace the
  files in place, so a snapshot is named by the date it was taken, and `findex_snapshot` in
  `dbt_project.yml` picks one.
- **sources → calc → mart**: sources unpivot the CSV's ~430 indicator columns to one row per economy,
  year, population group and indicator, and read the glossary; calc names the economies (short names for
  charts, the World Bank's aggregates told apart from countries), puts the 2022 fieldwork in the 2021
  round, keeps the indicators the glossary describes and picks the ~30 headline ones the marts carry
  (`findex_calc_indicators`); the marts are copied to
  `s3://data-lab-curated/world-bank-findex/mart/<name>.parquet` by the pipeline's curated step.
- **Pipeline**: Dagster's `world_bank_findex_job` ([dagster/README.md](../../../dagster/README.md)) runs it all:
  the raw cache, `dbt build --target lake` into schema `findex` of the DuckLake `lake` (where the tables
  can be queried), the curated parquet, then the page's JSON (`bi/static-html/sources/world-bank-findex/`), published
  to R2. On the default `dev` target the models build in memory, so nothing needs Neon.

| Mart | Grain |
|---|---|
| `indicators` | economy × round × indicator, all adults: share of adults (0–1), theme and label, the economy's kind (country, region, income group, developing, world), region and income group, adult population, rank among countries, latest round flag |
| `gaps` | economy × round × indicator × split (gender, income, age, education, labour force, urban/rural): each group's share and the gap in percentage points (the better-served group's minus the other's) |

Read the figures with Findex's caveats. They are survey estimates (~1,000 interviews per economy), so
small differences between countries or rounds are within the margin of error. In 2024 high-income
economies answered a shorter questionnaire (accounts and phones, not payments, saving, borrowing or
emergency funds), so for those the aggregates of developing economies are the ones to read. Covid moved
the 2021 round to 2022 in 16 countries; they count as 2021. Rural and urban are in the 2024 round only.
"Made a digital payment" in developing economies falls from 2021 to 2024 while "made or received" rises,
which looks like a change in the questions: the page shows only the combined measure over time. About 160
of the CSV's columns aren't in the glossary (mostly shares of a sub-population, `*_s`, whose denominators
aren't documented) and are left out.

```sh
# build only these models (from the repo root; the S3 credentials come from .env)
set -a; source .env; set +a
cd dbt && uv run --group dbt dbt build --select world-bank-findex

# new snapshot: cache today's download, then set findex_snapshot in dbt/dbt_project.yml to its date
uv run --group dbt python dbt/scripts/findex_cache_raw.py
cd dbt && uv run --group dbt dbt build --select world-bank-findex

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run --group dbt dbt build --select world-bank-findex --target lake
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: world-bank-findex}'
cd bi/static-html && npm run sources -- world-bank-findex
uv run --group dbt python bi/static-html/scripts/publish_data.py world-bank-findex
```
