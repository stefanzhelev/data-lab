# Data Lab · Static HTML

The Evidence dashboards (`bi/evidence`) rebuilt as a static HTML site, made with [SvelteKit](https://svelte.dev/docs/kit):
[DuckDB](https://duckdb.org/docs/api/node_neo/overview) runs the SQL and writes small JSON files,
[ECharts](https://echarts.apache.org/) draws them. No SQL runs in the browser.

```bash
npm ci
npm run sources   # run the SQL in sources/ with DuckDB -> static/data/**/*.json (commit them)
npm run sources -- --cached eurostat   # the same, reusing the raw tables cached by the last full run
npm run dev       # http://localhost:5173/
npm run build     # static site in build/ (every page prerendered); npm run preview serves it
npm run check     # svelte-check (types in JSDoc)
npm run deploy    # build and deploy this site (the root of stefanzhelev.com) on its own, see below
```

`npm run sources -- energy` runs one source only. A full run reads every source again (Eurostat's
35 datasets take about 15 seconds, loaded in parallel) and caches the raw tables in
`.cache/<source>.duckdb` (not in git); `--cached` reads them from there, for working on the queries.

Two dashboards: **Electricity transition** (`/energy/electricity-transition/`, OWID data) and the
**EU energy report** (`/energy/eurostat/`, 14 sections and 47 charts on Eurostat data), the same as the
Evidence pages. **Anthropic Economic Index** (`/ai/anthropic-economic-index/`) is on this site only: its
source reads the parquet marts the dbt project in `dbt/models/anthropic-economic-index/` writes to the
Hugging Face S3 bucket `data-lab-curated` (under `anthropic-economic-index/mart/`), so `npm run sources` for it needs the `DATALAB_S3_*`
variables (read from the repo's `.env`). **AI data centers** (`/ai/ai-data-centers/`) is built the same way, from the
marts of `dbt/models/epoch-ai-data-centers/` (under `epoch-ai-data-centers/` in the same bucket). **The European AI adoption gap** (`/ai/european-ai-adoption-gap/`) reads the marts of
`dbt/models/eurostat-ai-adoption/` (under `eurostat-ai-adoption/`), which a Dagster job builds into a DuckLake. **Financial access** (`/fintech/financial-access/`) reads the marts of
`dbt/models/imf-financial-access/` (under `imf-financial-access/`). **Global Findex** (`/fintech/global-findex/`) reads the marts of
`dbt/models/world-bank-findex/` (under `world-bank-findex/`). **Cashless payments** (`/fintech/cashless-payments/`) reads the marts of
`dbt/models/bis-cpmi-payments/` (under `bis-cpmi-payments/`). **Static BI as code** (`/data-stack/static-bi/`) compares this app with the Evidence,
Observable and marimo builds of the Electricity transition page; its content and load measurements are in
`src/routes/data-stack/static-bi/tools.js` (re-measure after upgrading a tool). **The Self-Hosted Data Stack**
(`/data-stack/self-hosted-data-stack/`) is an article on the cluster copied into `infra/` (its card's code link
points there); the counts in it are of `infra/flux-apps` and `infra/flux-clusters`, recount them after copying in a new app.

## Deploy

Each BI tool of [stefanzhelev.com](https://stefanzhelev.com) is its own Cloudflare Pages
project and deploys on its own with `bi/deploy.py <tool>`, run locally (there are no deploy workflows):

| Tool | Folder | Pages project | Deploy locally |
|---|---|---|---|
| static HTML (this app) | `/` | `stefanzhelev-datalab` (has the custom domain) | `npm run deploy` here |
| Evidence | `/evidence/` | `stefanzhelev-datalab-evidence` | `npm run deploy` in `bi/evidence` |
| marimo | `/marimo/` | `stefanzhelev-datalab-marimo` | `npm run deploy` in `bi/marimo` |
| Observable | `/observable/` | `stefanzhelev-datalab-observable` | `npm run deploy` in `bi/observable` |

This app's project forwards `/evidence/*`, `/marimo/*` and `/observable/*` to the others with a Pages
Function, `functions/_middleware.js`; `static/_routes.json` limits the function to those paths, so
this site's own pages are plain static files. The projects are in `infra/cloudflare.tf`; their
pages.dev hosts (`tofu output tool_pages_dev`) must match the ones in the middleware.

`deploy:dry-run` builds and stages the site in `dist/<tool>/` (repo root) without uploading anything.
A deploy publishes your working tree as it is, committed or not. It reads the repo's `.env`:

| Variable | For |
|---|---|
| `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` | the Pages deploy (wrangler) |
| `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET` (default `data-lab`) | Evidence and Observable only: uploading their DuckDB-WASM files, over Pages' 25 MiB limit, to R2 |

The R2 keys are those of the token `infra/` creates for deploys (object read/write on the bucket; other R2
keys may not be allowed to write to it). Once, from the repo root (direnv loads the tofu state
passphrase):

```bash
cd infra && tofu apply   # creates the tools' Pages projects and records the two outputs below
printf 'R2_ACCESS_KEY_ID=%s\nR2_SECRET_ACCESS_KEY=%s\n' \
  "$(tofu output -raw r2_access_key_id)" "$(tofu output -raw r2_secret_access_key)" >> ../.env
```

Before building, a deploy checks that the variables it needs are set and that the R2 keys can write
to the bucket, so a missing or wrong key fails in a second, not after the build.

## Layout

The same structure as the Evidence project, with SvelteKit's folder names:

| Evidence | Here | What |
|---|---|---|
| | `sources/<source>/setup.sql` (optional) | Runs first: credentials (`CREATE SECRET`) and settings; `${VAR}` in it is filled in from the environment or the repo's `.env` |
| `sources/<source>/<query>.sql` (source queries) | `sources/<source>/tables/<name>.sql` | Raw tables, loaded first (in parallel) as table `<name>` and not exported; the Eurostat ones are copies of Evidence's |
| `sources/<source>/connection.yaml` | `sources/<source>/connection.sql` | Runs next, in the same in-memory DuckDB: loads files, defines shared tables and views (the Evidence page's shared queries) |
| the SQL blocks in a page | `sources/<source>/<page>/[<section>/]<query>.sql` | One query per result the page draws -> `static/data/<source>/<page>/.../<query>.json` |
| `source-data/` (committed query results) | `static/data/` (committed JSON) | What `dev` and `build` read; CI never needs DuckDB or the source files |
| `pages/<topic>/<page>/index.md` | `src/routes/<topic>/<page>/+page.svelte` (+ `+page.js` loads its JSON) | One folder per page, with its card images `thumbnail.png` / `thumbnail-dark.png` |
| `components/` | `src/lib/` | `OnThisPage` (the dashboards' sticky "On this page" column on wide screens, built from their `h2`/`h3` headings), `PageTitle` (a page's `<h1>` and tab title, "<title> · Stefan Zhelev", from its card in `cards.js`), `Chart` (ECharts, 16:9) and `DataTable`, both with save-image and download-data buttons on hover (`ExportButtons`, `export.js`), `charts.js` (line, stacked area and bar chart options from a wide table, with fixed colours per series name), `BigValue`, `Dropdown`, `ButtonGroup`, and the home page's `Gallery` (topic and technology filters, `PillRow`, `GalleryCard`); the cards are in `cards.js`, the technologies and their icons in `stack.js` |
| `static/` | `static/` | Favicons, logo, default card images |

SQL paths are relative to `bi/static-html/` (e.g. `read_csv('../../data/input/owid_energy.csv')`).

## The JSON: only what the charts need

`scripts/sources.mjs` writes every result as a table, `{"columns": [...], "rows": [[...], ...]}`: the
column names once instead of on every row. ECharts reads that directly as a dataset
(`dataset: { dimensions: columns, source: rows }`), and `objects()` in `src/lib/data.js` turns it into
row objects for the other components. Keep the files small in the SQL itself: select only the columns
a chart draws, round values to the precision shown, and pivot to wide form (one column per series)
where the chart has several series.

## Interactivity happens in the sources

Anything a viewer can pick is precomputed. A query that starts with

```sql
-- split: country
```

is written once per value of that column, without the column:
`<query>/<value-slug>.json`, plus `<query>/index.json`, which lists each value with its file. A
dropdown takes its options from the index and fetches only the picked file (`useSplit` in
`src/lib/split.svelte.js`). Several columns work too: `-- split: country, sector` writes one file
per country and sector (the EU report's sector buttons and country dropdown). The Electricity
transition page loads ~20 KB of JSON up front; each country in its dropdown is a ~1 KB file.
Searching and paging the data table only filter rows the page already has.

## Adding a page

1. Write its queries in `sources/<source>/<topic>/<page>/` (or a new source with its own
   `tables/` and `connection.sql`) and run `npm run sources`.
2. Add `src/routes/<topic>/<page>/+page.js` (load the JSON with `tables()` from `#lib/data.js`) and
   `+page.svelte` (charts with `<Chart name="file-name" data={table} option={(p) => ({ ... })}/>`:
   `p` is the theme's palette, so charts recolour with the light/dark toggle; `data` is what the
   download button saves as CSV, `name` names the PNG and CSV files).
3. Add a card to `src/lib/cards.js` (its `published` date, YYYY-MM-DD, shows in the page header; its `stack` lists keys of `src/lib/stack.js`; add a tool and its icon there). After `npm run build`, make its card images with
   `uv run bi/thumbnails.py static-html <topic>/<page>` (from the repo root: a screenshot of the page's first
   chart, or of the element marked `data-thumbnail` if the page has one, like the Static BI tier list), rebuild, and commit them. Start the page with `<PageTitle />`; its title (in title case) is
   the card's.

The home page filters by topic and technology, kept in the URL (`/?topic=Energy&technology=duckdb`),
like the Evidence gallery; the header's topic crumb links to the gallery filtered by it.

Chart colours are in `src/lib/palette.js` (a colourblind-checked categorical order, and a
one-hue sequential ramp per theme); page colours in `src/app.css`. Dark is the default.
