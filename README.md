# Data Lab

Small data projects built in several BI tools side by side, from the same data and the same SQL, so
the tools can be compared on the same dashboards. Published at
[stefanzhelev.com](https://stefanzhelev.com).

## What's on the site

| URL | Tool | Source |
|---|---|---|
| [`/`](https://stefanzhelev.com/) | Static HTML: [SvelteKit](https://svelte.dev/docs/kit) + [ECharts](https://echarts.apache.org/), data precomputed with [DuckDB](https://duckdb.org/) | [`bi/static-html/`](bi/static-html/README.md) |
| [`/evidence/`](https://stefanzhelev.com/evidence/) | [Evidence](https://github.com/evidence-dev/evidence) (open source, v40) | `bi/evidence/` |
| [`/marimo/`](https://stefanzhelev.com/marimo/) | [marimo](https://marimo.io/) notebooks, as a gallery made with [barnacles](https://github.com/stefanzhelev/barnacles) | `bi/marimo/` |
| [`/observable/`](https://stefanzhelev.com/observable/) | [Observable Framework](https://observablehq.com/framework/) (v1.13) | [`bi/observable/`](bi/observable/README.md) |

The same content in each tool:

| | Static HTML | Evidence | marimo | Observable |
|---|---|---|---|---|
| **Electricity transition**: who is moving off fossil electricity? (Our World in Data) | `/energy/electricity-transition/` | `/evidence/energy/electricity-transition/` | `/marimo/notebooks/energy/electricity-transition/` | `/observable/energy/electricity-transition` |
| **EU energy report**: 14 sections on Eurostat's energy database | `/energy/eurostat/` | `/evidence/energy/eurostat/` | | |
| **Anthropic Economic Index**: how people use Claude, five periods of Anthropic's releases ([dbt pipeline](dbt/models/anthropic-economic-index/README.md)) | `/ai/anthropic-economic-index/` | | | |
| **AI data centers**: power, chips and cost of the largest AI data centers, built and planned (Epoch AI; [dbt pipeline](dbt/models/epoch-ai-data-centers/README.md)) | `/ai/ai-data-centers/` | | | |
| **Financial access**: branches, ATMs, accounts, mobile money and the gender gap in ~190 countries (IMF Financial Access Survey; [dbt pipeline](dbt/models/imf-financial-access/README.md)) | `/fintech/financial-access/` | | | |
| **Global Findex**: who has an account, and how adults pay, save, borrow and cope with emergencies in ~140 economies (World Bank Global Findex 2025; [dbt pipeline](dbt/models/world-bank-findex/README.md)) | `/fintech/global-findex/` | | | |
| **Cashless payments**: cards, credit transfers, fast payments, cheques and cash in 26 economies, 2012-2024 (BIS CPMI payment statistics; [dbt pipeline](dbt/models/bis-cpmi-payments/README.md)) | `/fintech/cashless-payments/` | | | |
| **Customer orders**: cleaning and reconciling a messy orders feed | | | `/marimo/notebooks/practice/customer-orders/` | `/observable/practice/customer-orders` |

The static HTML site also has [`/data-stack/static-bi/`](https://stefanzhelev.com/data-stack/static-bi/), a
comparison of the four tools on the Electricity transition dashboard: build workflow, agent-assisted editing, Git
review, deployment, interactivity and measured load (`bi/static-html/src/routes/data-stack/static-bi/`).

Each site's home page is a gallery of its pages. `bi/jupyter/` (not published) has the customer-orders
pipeline in pandas and in DuckDB, and a timed pipeline exercise with its tests.

## Repository

| Path | What |
|---|---|
| `bi/<tool>/` | One folder per BI tool (above), plus `bi/jupyter/` |
| `bi/deploy.py` | Deploys one tool to its own Cloudflare Pages project ([Deploy](#deploy)) |
| `bi/thumbnails.py` | Screenshots the Evidence and static HTML pages for their gallery cards (run by hand, committed) |
| `data/input/` | The source files (CSV); sources and licences in [`data/input/README.md`](data/input/README.md) |
| `data/output/` | Files the notebooks write |
| `infra/` | OpenTofu for Cloudflare (R2, Pages, DNS, tokens) and GitHub (Actions secrets); [`infra/README.md`](infra/README.md) |
| `dagster/`, `dbt/` | One Dagster job per data source (run history in Neon Postgres, logs in a Hugging Face S3 bucket), each the same four layers: raw files cached in the Hugging Face S3 bucket `data-lab-raw`, dbt models in the one DuckLake `lake` (catalog in Neon, data in `data-lab-curated/lake/`), the marts as parquet in `data-lab-curated/<folder>/mart/`, and the pages' JSON in R2; plus a smoke test; [`dagster/README.md`](dagster/README.md) |
| `dbt/models/anthropic-economic-index/` | Anthropic Economic Index releases stacked into one time series with dbt, through raw, lake, curated and page data like every source (`anthropic-economic-index/` in each bucket); [README](dbt/models/anthropic-economic-index/README.md) |
| `dbt/models/bis-cpmi-payments/` | The BIS's CPMI payment statistics (the comparative tables' ~310 series of cashless payments by instrument, fast payments, cash, cards and terminals, by country and year, scaled to plain units) with dbt, through raw, lake, curated and page data like every source (`bis-cpmi-payments/` in each bucket); [README](dbt/models/bis-cpmi-payments/README.md) |
| `dbt/models/epoch-ai-data-centers/` | Epoch AI's AI data centers (sites, timelines, chips) as month-end capacity series with dbt, through raw, lake, curated and page data like every source (`epoch-ai-data-centers/` in each bucket); [README](dbt/models/epoch-ai-data-centers/README.md) |
| `dbt/models/imf-financial-access/` | The IMF's Financial Access Survey (~30 comparable series of access to and use of financial services, by country and year, implausible values dropped) with dbt, through raw, lake, curated and page data like every source (`imf-financial-access/` in each bucket); [README](dbt/models/imf-financial-access/README.md) |
| `dbt/models/world-bank-findex/` | The World Bank's Global Findex Database 2025 (survey rounds 2011-2024 by economy and population group, ~30 headline measures, and the gaps between groups) with dbt, through raw, lake, curated and page data like every source (`world-bank-findex/` in each bucket); [README](dbt/models/world-bank-findex/README.md) |
| `dbt/models/eurostat-ai-adoption/` | Eurostat's AI adoption surveys (enterprises by size and sector, individuals using generative AI) as country gaps to the EU, with dbt, through raw, lake, curated and page data like every source (`eurostat-ai-adoption/` in each bucket); [README](dbt/models/eurostat-ai-adoption/README.md) |
| `dbt/models/eurostat-energy/` | The EU energy report's data: 32 Eurostat energy datasets (the series the page uses), their code lists and Eurostat's table of contents, one mart per table, with dbt, through raw, lake, curated and page data like every source (`eurostat-energy/` in each bucket); [README](dbt/models/eurostat-energy/README.md) |
| `dbt/models/owid-energy/` | Our World in Data's energy dataset as one country-year table for the electricity transition page, with dbt, through raw, lake, curated and page data like every source (`owid-energy/` in each bucket); [README](dbt/models/owid-energy/README.md) |

## Run locally

```bash
uv sync                                    # Python: marimo, barnacles, DuckDB, ruff
uv run barnacles serve bi/marimo           # marimo gallery at http://127.0.0.1:8000
uv run barnacles edit bi/marimo            # edit the notebooks in marimo
uv run --group jupyter jupyter lab         # the Jupyter notebooks

cd bi/static-html && npm ci && npm run dev # static HTML site at http://localhost:5173/
cd bi/evidence && npm ci && npm run dev    # Evidence (port 3000)
cd bi/observable && npm ci && npm run dev  # Observable Framework (port 3000)
```

**Refreshing the data.** The static HTML site's data comes from the data sources' Dagster jobs: each
caches its source, rebuilds it in the DuckLake, writes its marts as parquet and publishes the pages'
JSON to R2 ([`dagster/README.md`](dagster/README.md)); the site shows it after its next
`npm run deploy`. The Evidence site builds from query results committed to the repo
(`bi/evidence/source-data/`): run `npm run sources` there and commit the result (its Eurostat data is
read from the API, the rest from `data/input/`).

**marimo notes.** Notebooks that read `data/` run once at build time (`mode: html` in
`bi/marimo/marimo.yaml`). `html-wasm` notebooks run in the browser, so `electricity_transition.py` fetches its CSV from
GitHub (`main`) there. A package a notebook imports also goes in `pyproject.toml`'s `dev` group, since
barnacles exports the notebooks in this environment.

## Deploy

Every tool is its own Cloudflare Pages project, deployed on its own from the dev environment:

| Tool | Pages project | Deploy locally |
|---|---|---|
| Static HTML (`/`) | `stefanzhelev-datalab`, with the custom domain | `npm run deploy` in `bi/static-html` |
| Evidence (`/evidence/`) | `stefanzhelev-datalab-evidence` | `npm run deploy` in `bi/evidence` |
| marimo (`/marimo/`) | `stefanzhelev-datalab-marimo` | `npm run deploy` in `bi/marimo` |
| Observable (`/observable/`) | `stefanzhelev-datalab-observable` | `npm run deploy` in `bi/observable` |

- The root project forwards `/evidence/*`, `/marimo/*` and `/observable/*` to the tools' projects
  with a Pages Function (`bi/static-html/functions/_middleware.js`); the root's own pages are plain
  static files.
- Pages rejects files over 25 MiB, so the DuckDB-WASM files that Evidence and Observable bundle go
  to R2, at `data.stefanzhelev.com/lab-assets/<tool>/`.
- Local deploys read the Cloudflare and R2 credentials from `.env`; `npm run deploy:dry-run` builds
  without uploading. One-time setup: [`bi/static-html/README.md`](bi/static-html/README.md#deploy).
- Old `/notebooks/…` links redirect to `/marimo/notebooks/…`. The Evidence dashboards were at the
  root until 2026-12-01; those paths now show the static HTML versions.

## CI

The BI sites are built, checked and deployed by hand from the dev environment (`bi/deploy.py <tool>`); CI doesn't build or deploy them. Lint (`uv run ruff check . && uv run ruff format --check .`), `marimo check` and the Jupyter notebook tests are also run locally.

| Workflow | Runs on | Does |
|---|---|---|
| [`infra.yml`](.github/workflows/infra.yml) | changes in `infra/` | `tofu fmt` and `tofu validate` (`tofu apply` runs locally) |
| [`dagster.yml`](.github/workflows/dagster.yml) | started by hand | runs a Dagster job, e.g. a source's pipeline, optionally from an earlier raw snapshot ([`dagster/README.md`](dagster/README.md)) |

## Licence

Code: [MIT](LICENSE). Data: synthetic orders data and [Our World in Data](https://github.com/owid/energy-data),
both CC BY 4.0 ([`data/input/README.md`](data/input/README.md)), and
[Eurostat](https://ec.europa.eu/eurostat) data, read from its API
([copyright notice](https://ec.europa.eu/eurostat/web/main/help/copyright-notice): CC BY 4.0, reuse
with the source acknowledged).
