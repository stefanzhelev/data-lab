# BIS: CPMI payment statistics

The payment statistics of the BIS's Committee on Payments and Market Infrastructures (CPMI), the "Red
Book" ([data.bis.org/topics/CPMI_CT](https://data.bis.org/topics/CPMI_CT/data)): for the CPMI's 26 member
countries and the euro area, from 2012, how many cashless payments people and businesses made and of what
value (credit transfers, direct debits, cheques, cards and e-money, and fast payments), how much cash is in
circulation, cash withdrawals and deposits, payment cards and terminals, and payment service providers. The
comparative tables put them on a common footing: in USD, per inhabitant, in % of GDP, as shares and as
growth rates. Source: BIS, CPMI payment statistics.

- **Raw cache**: `dbt/scripts/cpmi_cache_raw.py` copies the topic's five bulk downloads (zipped "flat"
  CSVs: the comparative tables `WS_CPMI_CT1`, and `CASHLESS`, `DEVICES`, `INSTITUT` and `MACRO`, the
  series they are computed from in local currency) to `s3://data-lab-raw/bis-cpmi-payments/<snapshot>/`,
  each zip's CSV gzipped (~42 MB of CSV, ~1.4 MB gzipped). The BIS replaces the files in place, so a
  snapshot is named by the date it was taken, and `cpmi_snapshot` in `dbt_project.yml` picks one.
- **sources → calc → mart**: the models read the comparative tables (the other four are cached, not yet
  modelled). sources split the CSV's "CODE: Label" columns and drop the missing values ("NaN"); calc keys
  each of the ~310 series by its codes (`M.N.Q.B.Z.Z.Z`: cashless payments, number, per inhabitant,
  credit transfers), scales values published in thousands, millions or billions to plain units, and pivots
  cashless payments by instrument (`cpmi_calc_instruments`); the marts are copied to
  `s3://data-lab-curated/bis-cpmi-payments/mart/<name>.parquet` by the pipeline's curated step.
- **Pipeline**: Dagster's `bis_cpmi_payments_job` ([dagster/README.md](../../../dagster/README.md)) runs it all:
  the raw cache, `dbt build --target lake` into schema `cpmi` of the DuckLake `lake` (where the tables
  can be queried), the curated parquet, then the page's JSON (`bi/static-html/sources/bis-cpmi-payments/`), published
  to R2. On the default `dev` target the models build in memory, so nothing needs Neon.

| Mart | Grain |
|---|---|
| `indicators` | economy × series × year, every series of the comparative tables: table, indicator, measure, unit and breakdown labels, value in plain units (USD, numbers, persons; ratios as published), rank among countries, latest year flag |
| `instruments` | economy × year × payment instrument (credit transfers, direct debits, cheques, cards and e-money and its kinds of card, other, money remittances): number and value, in total, per inhabitant, as shares of all cashless payments, per payment, growth |
| `countries` | economy × year: population and GDP, cash in circulation (USD, % of GDP, % of M1, per inhabitant), cashless and fast payments (number, per inhabitant, value, shares), card, credit transfer and cheque shares, cards per inhabitant, POS terminals and ATMs per million inhabitants, cash withdrawals per inhabitant |

Read the figures with the CPMI's caveats. Countries report what they collect, so coverage varies: the euro
area publishes cash but not payments (its six members here publish theirs), Hong Kong publishes cash and
some card and e-money payments, the Netherlands no total of cashless payments for 2024, and Russia nothing
after 2023. Where a country publishes the kinds of card payment but not their total (Japan's number of
payments, Hong Kong), the instruments mart sums them (`is_derived`); Japan doesn't report the number of
credit card payments, so its card count is debit cards and e-money. The BIS's shares don't always add up
(France 2020: 109%), which a test reports as a warning. Values in USD are converted at each year's
exchange rate, so they move with the dollar.

```sh
# build only these models (from the repo root; the S3 credentials come from .env)
set -a; source .env; set +a
cd dbt && uv run --group dbt dbt build --select bis-cpmi-payments

# new snapshot: cache today's download, then set cpmi_snapshot in dbt/dbt_project.yml to its date
uv run --group dbt python dbt/scripts/cpmi_cache_raw.py
cd dbt && uv run --group dbt dbt build --select bis-cpmi-payments

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run --group dbt dbt build --select bis-cpmi-payments --target lake
cd dbt && uv run --group dbt dbt run-operation export_marts --target lake --args '{folder: bis-cpmi-payments}'
cd bi/static-html && npm run sources -- bis-cpmi-payments
uv run --group dbt python bi/static-html/scripts/publish_data.py bis-cpmi-payments
```
