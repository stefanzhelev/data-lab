# Data Lab

One data stack that takes public data sources to published pages, at
[stefanzhelev.com](https://stefanzhelev.com). Now and then a page tries an alternative tool on the same
data, to compare it with the stack.

## Stack

| | |
|---|---|
| [Dagster](https://dagster.io/) | Orchestration: one job per data source, run locally or from GitHub Actions; run history in Neon Postgres ([`dagster/`](dagster/README.md)) |
| [dbt](https://www.getdbt.com/) | The models, one folder per source in [`dbt/models/`](dbt/models/) |
| [DuckLake](https://ducklake.select/) on [DuckDB](https://duckdb.org/) | The lake the models build into |
| Static HTML | The site: [SvelteKit](https://svelte.dev/docs/kit) + [ECharts](https://echarts.apache.org/), on Cloudflare Pages, with every page's data precomputed as JSON ([`bi/static-html/`](bi/static-html/README.md)) |
| [Claude Code](https://claude.com/claude-code) | How the pipelines, pages and this repo are built |

### Storage layers

Every source passes through the same layers, one folder (or schema) per source:

| Layer | Where | What |
|---|---|---|
| raw | S3 bucket `data-lab-raw` (Hugging Face) | The source's files, byte for byte, per snapshot; every later layer can be rebuilt from them |
| lake | DuckLake `lake` | The dbt models, one schema per source; catalog in Neon, data in `data-lab-curated/lake/` |
| curated | S3 bucket `data-lab-curated` (Hugging Face) | The marts as parquet, `<source>/mart/<mart>.parquet`, readable without DuckLake |
| page data | R2, `data.stefanzhelev.com/lab-data/` | The JSON the pages draw, made from the curated parquet |

A failed run stops its own source only; every layer keeps that source's last good files. Details in
[`dagster/README.md`](dagster/README.md).

## Pages

| Page | Source | dbt pipeline |
|---|---|---|
| [Anthropic Economic Index](https://stefanzhelev.com/ai/anthropic-economic-index/): how people use Claude, five periods of releases | Anthropic | [`anthropic-economic-index`](dbt/models/anthropic-economic-index/README.md) |
| [AI data centers](https://stefanzhelev.com/ai/ai-data-centers/): power, chips and cost of the largest AI data centers, built and planned | Epoch AI | [`epoch-ai-data-centers`](dbt/models/epoch-ai-data-centers/README.md) |
| [European AI adoption](https://stefanzhelev.com/ai/european-ai-adoption-gap/): enterprises and individuals, each country's gap to the EU | Eurostat | [`eurostat-ai-adoption`](dbt/models/eurostat-ai-adoption/README.md) |
| [Electricity transition](https://stefanzhelev.com/energy/electricity-transition/): who is moving off fossil electricity? | Our World in Data | [`owid-energy`](dbt/models/owid-energy/README.md) |
| [EU energy report](https://stefanzhelev.com/energy/eurostat/): 14 sections on Eurostat's energy database | Eurostat | [`eurostat-energy`](dbt/models/eurostat-energy/README.md) |
| [Financial access](https://stefanzhelev.com/fintech/financial-access/): branches, ATMs, accounts, mobile money and the gender gap in ~190 countries | IMF Financial Access Survey | [`imf-financial-access`](dbt/models/imf-financial-access/README.md) |
| [Global Findex](https://stefanzhelev.com/fintech/global-findex/): who has an account, and how adults pay, save, borrow and cope with emergencies in ~140 economies | World Bank Global Findex 2025 | [`world-bank-findex`](dbt/models/world-bank-findex/README.md) |
| [Cashless payments](https://stefanzhelev.com/fintech/cashless-payments/): cards, credit transfers, fast payments, cheques and cash in 26 economies, 2012-2024 | BIS CPMI payment statistics | [`bis-cpmi-payments`](dbt/models/bis-cpmi-payments/README.md) |

Data stack articles: [The Self-Hosted Data Stack](https://stefanzhelev.com/data-stack/self-hosted-data-stack/)
and [Static BI as Code](https://stefanzhelev.com/data-stack/static-bi/), which compares the static HTML site
with the alternatives below on the Electricity transition dashboard.

### Alternatives

The same dashboards in other tools, each its own Cloudflare Pages project behind a path of the site.
They are not part of the stack: Evidence builds from query results committed in `bi/evidence/source-data/`
(`npm run sources` there), the others read `data/input/`.

| Tool | URL | Pages |
|---|---|---|
| [Evidence](https://github.com/evidence-dev/evidence) (v40) | [`/evidence/`](https://stefanzhelev.com/evidence/) | Electricity transition, EU energy report |
| [marimo](https://marimo.io/), as a gallery made with [barnacles](https://github.com/stefanzhelev/barnacles) | [`/marimo/`](https://stefanzhelev.com/marimo/) | Electricity transition, Customer orders |
| [Observable Framework](https://observablehq.com/framework/) (v1.13) | [`/observable/`](https://stefanzhelev.com/observable/) | Electricity transition, Customer orders |
| Jupyter (not published) | | Customer orders in pandas and in DuckDB, a timed pipeline exercise with its tests |

## Run locally

Once: copy `.env.example` to `.env` and fill it in, run `direnv allow` and `direnv allow dagster`
([`dagster/README.md`](dagster/README.md#local-run)), then `npm run setup`.

The root `package.json` holds scripts only: the site's packages stay in `bi/static-html/`, the Python
ones in `pyproject.toml` (uv).

| Command | Does |
|---|---|
| `npm run setup` | Installs the Python packages (`uv sync --group dagster`) and the site's (`npm ci` in `bi/static-html`), and writes the dbt manifest the jobs load |
| `npm run dev` | The site at http://localhost:5173/ |
| `npm run dagster` | The Dagster UI at http://localhost:3000, with the run history from Neon |
| `npm run dagster:job -- <job>` | Runs one job without the UI, e.g. `npm run dagster:job -- owid_energy_job`; extra options follow the job, e.g. `-- eurostat_ai_adoption_job --tags '{"snapshot": "2026-12-05"}'` |
| `npm run dbt:parse` | Rewrites the dbt manifest, after changing a model |
| `npm run check` | `svelte-check` on the site |
| `npm run build` | Builds the site to `bi/static-html/build/` |
| `npm run deploy` | Builds and deploys the site (`deploy:dry-run` builds without uploading) |
| `npm run lint` | `ruff check` and `ruff format --check` |

The Dagster scripts run under `direnv exec dagster`, so they get `dagster/.envrc` (`DAGSTER_HOME`, the
logs bucket's keys) from any folder. Without it, runs would go to a throwaway local folder instead of Neon.

A job refreshes a source's page data in R2; the site shows it after the next `npm run deploy`.

The alternatives run from their own folders:

```bash
uv run barnacles serve bi/marimo           # marimo gallery at http://127.0.0.1:8000
uv run barnacles edit bi/marimo            # edit the notebooks in marimo
uv run --group jupyter jupyter lab         # the Jupyter notebooks
cd bi/evidence && npm ci && npm run dev    # Evidence (port 3000)
cd bi/observable && npm ci && npm run dev  # Observable Framework (port 3000)
```

marimo notebooks that read `data/` run once at build time (`mode: html` in `bi/marimo/marimo.yaml`).
`html-wasm` notebooks run in the browser, so `electricity_transition.py` fetches its CSV from GitHub
(`main`) there. A package a notebook imports also goes in `pyproject.toml`'s `dev` group, since
barnacles exports the notebooks in this environment.

## Repository

| Path | What |
|---|---|
| `dagster/` | The Dagster jobs, one per source, all built from one list (`SOURCES`); [README](dagster/README.md) |
| `dbt/` | The dbt project: `models/<source>/` and `scripts/<prefix>_cache_raw.py` (the raw layer) per source |
| `bi/static-html/` | The site; `sources/<pages>/` holds the SQL that turns curated parquet into page JSON; [README](bi/static-html/README.md) |
| `bi/evidence/`, `bi/marimo/`, `bi/observable/`, `bi/jupyter/` | The alternatives |
| `bi/deploy.py` | Deploys one tool to its own Cloudflare Pages project ([Deploy](#deploy)) |
| `bi/thumbnails.py` | Screenshots the pages for their gallery cards (run by hand, committed) |
| `data/input/` | Source files (CSV) the alternatives read; sources and licences in [`data/input/README.md`](data/input/README.md) |
| `infra/` | OpenTofu for Cloudflare (R2, Pages, DNS, tokens) and GitHub (Actions secrets); [README](infra/README.md) |

## Deploy

Every tool is its own Cloudflare Pages project, deployed by hand from the dev environment:

| Tool | Pages project | Deploy |
|---|---|---|
| Static HTML (`/`) | `stefanzhelev-datalab`, with the custom domain | `npm run deploy` |
| Evidence (`/evidence/`) | `stefanzhelev-datalab-evidence` | `npm run deploy` in `bi/evidence` |
| marimo (`/marimo/`) | `stefanzhelev-datalab-marimo` | `npm run deploy` in `bi/marimo` |
| Observable (`/observable/`) | `stefanzhelev-datalab-observable` | `npm run deploy` in `bi/observable` |

- The root project forwards `/evidence/*`, `/marimo/*` and `/observable/*` to the tools' projects
  with a Pages Function (`bi/static-html/functions/_middleware.js`); the root's own pages are plain
  static files.
- Pages rejects files over 25 MiB, so the DuckDB-WASM files that Evidence and Observable bundle go
  to R2, at `data.stefanzhelev.com/lab-assets/<tool>/`.
- Local deploys read the Cloudflare and R2 credentials from `.env`. One-time setup:
  [`bi/static-html/README.md`](bi/static-html/README.md#deploy).
- Old `/notebooks/…` links redirect to `/marimo/notebooks/…`. The Evidence dashboards were at the
  root until 2026-12-01; those paths now show the static HTML versions.

## CI

The site is built, checked and deployed by hand (`npm run deploy`); CI doesn't build or deploy it.
Lint, `marimo check` and the Jupyter notebook tests also run locally.

| Workflow | Runs on | Does |
|---|---|---|
| [`infra.yml`](.github/workflows/infra.yml) | changes in `infra/` | `tofu fmt` and `tofu validate` (`tofu apply` runs locally) |
| [`dagster.yml`](.github/workflows/dagster.yml) | started by hand | runs a Dagster job, optionally from an earlier raw snapshot ([`dagster/README.md`](dagster/README.md)) |

## Licence

Code: [MIT](LICENSE). Data: synthetic orders data and [Our World in Data](https://github.com/owid/energy-data),
both CC BY 4.0 ([`data/input/README.md`](data/input/README.md)), and
[Eurostat](https://ec.europa.eu/eurostat) data, read from its API
([copyright notice](https://ec.europa.eu/eurostat/web/main/help/copyright-notice): CC BY 4.0, reuse
with the source acknowledged). The other sources' terms are in their dbt pipelines' READMEs.
