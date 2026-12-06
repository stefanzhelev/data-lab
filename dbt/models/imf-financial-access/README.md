# IMF: Financial Access Survey

The IMF's [Financial Access Survey](https://data.imf.org/en/datasets/IMF.STA:FAS) (FAS, dataflow
`IMF.STA:FAS`): what central banks and regulators report each year, from 2004 on, about access to and use
of financial services in about 190 countries: ATMs and branches, deposit and loan accounts, deposits
and loans as a share of GDP, mobile money and mobile and internet banking, and some of it by sex. Source:
IMF, Financial Access Survey; reuse is subject to the IMF's
[copyright and usage terms](https://www.imf.org/en/About/copyright-and-terms).

- **Raw cache**: `dbt/scripts/fas_cache_raw.py` copies the whole dataset (the SDMX 2.1 API's CSV, ~120 MB,
  gzipped to ~4 MB) and the code lists of its dimensions (SDMX-JSON) to
  `s3://data-lab-raw/imf-financial-access/<snapshot>/`. The IMF replaces the dataset in place, so a
  snapshot is named by the date it was taken, and `fas_snapshot` in `dbt_project.yml` picks one.
- **sources → calc → mart**: sources type the files as published; calc names the countries (short
  names for charts), picks the ~30 metrics modelled from FAS's ~190 published series (`fas_calc_metrics`: the
  headline series the IMF normalises per adults, per area or by GDP, so countries compare) and flags
  implausible values; the marts are copied to
  `s3://data-lab-curated/imf-financial-access/mart/<name>.parquet` by the pipeline's curated step.
- **Pipeline**: Dagster's `imf_financial_access_job` ([dagster/README.md](../../../dagster/README.md)) runs it all:
  the raw cache, `dbt build --target lake` into schema `fas` of the DuckLake `lake` (where the tables
  can be queried), the curated parquet, then the page's JSON (`bi/static-html/sources/imf-financial-access/`), published
  to R2. On the default `dev` target the models build in memory, so nothing needs Neon.

| Mart | Grain |
|---|---|
| `metrics` | country × year × metric: value, section (access, use, digital, gender), label and unit, rank among the countries reporting that year, latest year flag |
| `trends` | metric × year: countries reporting, quartiles and median of their values |
| `gender` | country × year × product (deposit accounts, depositors, loan accounts, borrowers at commercial banks): per 1,000 adult women and men, and the ratio |

Read the figures with FAS's caveats. Countries report what their regulators collect, so coverage varies
by metric (ATMs: ~160 countries a year; mobile money: ~60; by sex: ~55) and by year, and a median over
the countries reporting moves partly because the countries do. "Per 1,000 adults" counts accounts, not
people: one person can hold several, so values above 1,000 are common. "Commercial banks" are
deposit-taking corporations except the central bank. A few values are scaling errors in the source
(loans of trillions of % of GDP in Venezuela, mobile money transactions of 400,000% of GDP in Bhutan):
values above a metric's `max_plausible` are flagged in `fas_calc_metric_values` and left out of the marts
(72 of ~50,000 in the 2026-12-05 snapshot; a test fails past 1%).

```sh
# build only these models (from the repo root; the S3 credentials come from .env)
set -a; source .env; set +a
cd dbt && uv run --group dbt dbt build --select imf-financial-access

# new snapshot: cache today's download, then set fas_snapshot in dbt/dbt_project.yml to its date
uv run --group dbt python dbt/scripts/fas_cache_raw.py
cd dbt && uv run --group dbt dbt build --select imf-financial-access

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run --group dbt dbt build --select imf-financial-access --target lake
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: imf-financial-access}'
cd bi/static-html && npm run sources -- imf-financial-access
uv run --group dbt python bi/static-html/scripts/publish_data.py imf-financial-access
```
