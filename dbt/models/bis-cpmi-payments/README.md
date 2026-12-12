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
  the raw cache, `dbt build --target prod` into schema `cpmi` of the lake (parquet in S3, views in its
  DuckDB catalog, where the models can be queried), the curated parquet, then the page's JSON (`bi/static-html/sources/bis-cpmi-payments/`), published
  to R2. On the default `dev` target the models build in memory, so nothing is written to S3.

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
credit card payments, so its card count is debit cards and e-money.

Three of the BIS's totals of cashless payments are below the sum of their own instruments: France's
number of payments in 2020 (24.3bn published, 26.4bn the sum: its shares added up to 109%) and the United
Kingdom's value in 2014 and 2015 (USD 9.9tn and 9.3tn published, 11.3tn and 11.0tn the sum). A total can
be more than the instruments a country publishes, never less, so `cpmi_calc_values` takes the sum as the
total wherever the instruments exceed it by over 1%, and scales what is computed from it: per inhabitant,
per day, % of GDP, the shares of all cashless payments, the value per payment and growth. Corrected values
are marked `is_corrected` in every mart, keep the BIS's figure in `value_uncorrected`, and the test
`cpmi_corrections_known` lists them: a new snapshot with a correction more or fewer fails the build, so
a fix by the BIS shows up as a correction to take off the list. Values in USD are converted at each year's
exchange rate, so they move with the dollar.

```sh
# build only these models (from the repo root; the S3 credentials come from .env)
set -a; source .env; set +a
cd dbt && uv run dbt build --select bis-cpmi-payments

# new snapshot: cache today's download, then set cpmi_snapshot in dbt/dbt_project.yml to its date
uv run python dbt/scripts/cpmi_cache_raw.py
cd dbt && uv run dbt build --select bis-cpmi-payments

# the whole pipeline, as Dagster runs it (see dagster/README.md), or its steps by hand:
cd dbt && uv run dbt build --select bis-cpmi-payments --target prod
cd dbt && uv run dbt run-operation export_marts --target prod --args '{folder: bis-cpmi-payments}'
cd bi/static-html && npm run sources -- bis-cpmi-payments
uv run python bi/static-html/scripts/publish_data.py bis-cpmi-payments
```
