# Data Lab

Public data sources to published pages at [stefanzhelev.com](https://stefanzhelev.com), on one stack:
[Dagster](https://dagster.io/), [dbt](https://www.getdbt.com/), [DuckLake](https://ducklake.select/),
static HTML ([SvelteKit](https://svelte.dev/docs/kit) + [ECharts](https://echarts.apache.org/)) and
[Claude Code](https://claude.com/claude-code).

## npm scripts

Run from the repo root. The root `package.json` holds scripts only: the site's Node packages are in
`bi/static-html/`, the Python packages in `pyproject.toml` (uv).

Once: copy `.env.example` to `.env` and fill it in, run `direnv allow` and `direnv allow dagster`
([`dagster/README.md`](dagster/README.md#local-run)), then `npm run setup`.

| Command | Does |
|---|---|
| `npm run setup` | Installs everything: `uv sync --group dagster` (Dagster, dbt, DuckDB), `npm ci` in `bi/static-html` (the site's Node packages, exactly as pinned in its `package-lock.json`), then `dbt:parse` |
| `npm run dev` | The site at http://localhost:5173/, reading the published page data from R2 |
| `npm run sources -- <pages>` | Runs the page SQL in `bi/static-html/sources/<pages>/` with DuckDB on the curated parquet and writes the JSON to `bi/static-html/.data/` (not in git); `-- --cached <pages>` reuses the tables the last run cached, to work on the queries without rereading the marts |
| `npm run publish -- <pages>` | Replaces `lab-data/<pages>/` in R2 with that JSON, where the site reads it |
| `npm run dagster` | The Dagster UI at http://localhost:3000, with the run history from Neon |
| `npm run dagster:job -- <job>` | Runs one job without the UI, e.g. `-- owid_energy_job`; options follow the job, e.g. `-- eurostat_ai_adoption_job --tags '{"snapshot": "2026-12-05"}'` |
| `npm run dbt:parse` | Rewrites the dbt manifest the jobs load; run it after changing a model |
| `npm run check` | `svelte-check` on the site |
| `npm run build` | Builds the site to `bi/static-html/build/` |
| `npm run deploy` | Builds the site and deploys it to Cloudflare Pages (`deploy:dry-run` builds without uploading) |
| `npm run lint` | `ruff check` and `ruff format --check` |

Run `npm ci` in `bi/static-html`, not at the root: the root has no packages to install. Rerun
`npm run setup` after pulling a change to `package-lock.json` or `uv.lock`.

The Dagster scripts run under `direnv exec dagster`, so they get `dagster/.envrc` (`DAGSTER_HOME`, the
logs bucket's keys) from any folder; without it, runs go to a throwaway local folder instead of Neon.

## Storage

Each source has one Dagster job that takes it through four layers, a folder (or schema) per source:

| Layer | Where | What |
|---|---|---|
| raw | S3 bucket `data-lab-raw` (Hugging Face) | The source's files, byte for byte, per snapshot; every later layer can be rebuilt from them |
| lake | DuckLake `lake` | The dbt models, one schema per source; catalog in Neon, data in `data-lab-curated/lake/` |
| curated | S3 bucket `data-lab-curated` (Hugging Face) | The marts as parquet, `<source>/mart/<mart>.parquet`, readable without DuckLake |
| bi_web_app | R2, `data.stefanzhelev.com/lab-data/` | The JSON the site's pages draw, made from the curated parquet; live after the next `npm run deploy` |

A failed run stops its own source only; every layer keeps that source's last good files. Details in
[`dagster/README.md`](dagster/README.md).

## CI

| Workflow | Runs on | Does |
|---|---|---|
| [`infra.yml`](.github/workflows/infra.yml) | changes in `infra/` | `tofu fmt` and `tofu validate` (`tofu apply` runs locally) |
| [`dagster.yml`](.github/workflows/dagster.yml) | started by hand | runs a Dagster job, optionally from an earlier raw snapshot |

The site is built and deployed by hand (`npm run deploy`).

## Licence

Code: [MIT](LICENSE). Data: synthetic orders data and [Our World in Data](https://github.com/owid/energy-data),
both CC BY 4.0 ([`data/input/README.md`](data/input/README.md)), and
[Eurostat](https://ec.europa.eu/eurostat) data, read from its API
([copyright notice](https://ec.europa.eu/eurostat/web/main/help/copyright-notice): CC BY 4.0, reuse
with the source acknowledged). The other sources' terms are in their dbt pipelines' READMEs.
