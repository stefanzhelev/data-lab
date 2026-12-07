# Data Lab

Compare performance across data stack configurations. The findings are available at [stefanzhelev.com](https://stefanzhelev.com).

## npm scripts


| Command | Does |
|---|---|
| `npm run setup` | Installs everything: `uv sync` (the stack: Dagster, dbt, DuckDB, boto3; plus the `dev` group: ruff, marimo, Jupyter), `npm ci` in `bi/static-html` (the site's Node packages, exactly as pinned in its `package-lock.json`), then `dbt:parse` |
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

## Licence

Code: [MIT](LICENSE). Data: synthetic orders data and [Our World in Data](https://github.com/owid/energy-data),
both CC BY 4.0 ([`bi/publish_input.py`](bi/publish_input.py), which uploads them to R2), and
[Eurostat](https://ec.europa.eu/eurostat) data, read from its API
([copyright notice](https://ec.europa.eu/eurostat/web/main/help/copyright-notice): CC BY 4.0, reuse
with the source acknowledged). The other sources' terms are in their dbt pipelines' READMEs.
