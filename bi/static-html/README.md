# Data Lab · Static HTML

The Evidence dashboards (`bi/evidence`) rebuilt as a static HTML site, made with [SvelteKit](https://svelte.dev/docs/kit):
[DuckDB](https://duckdb.org/docs/api/node_neo/overview) runs the SQL and writes small JSON files,
[ECharts](https://echarts.apache.org/) draws them. No SQL runs in the browser.

```bash
npm ci
npm run sources -- energy   # run one source's SQL in sources/ with DuckDB -> .data/energy/**/*.json (not in git)
uv run python scripts/publish_data.py energy   # publish it to R2, where the pages read it
npm run dev       # http://localhost:5173/, reads .data/ where you have it, else the published data
npm run build     # static site in build/ (every page prerendered, its data from R2 inlined); npm run preview serves it
npm run check     # svelte-check (types in JSDoc)
npm run deploy    # build and deploy this site (the root of stefanzhelev.com) on its own, see below
```

**Where the data comes from.** Every page's data goes through the same layers: a source's raw files
cached in the Hugging Face S3 bucket `data-lab-raw`, built with dbt into the lake (parquet in S3, a DuckDB catalog of views), its marts copied
as parquet to `data-lab-curated/<folder>/mart/`, then the SQL here (`sources/<source>/`) turns those into
small JSON files, which `scripts/publish_data.py` puts in the R2 bucket behind data.stefanzhelev.com,
under `lab-data/<source>/`. The pages fetch them from there (`src/lib/data.js`): at build time, when
prerendering inlines them into the HTML, and in the browser for the files behind a dropdown. The JSON
isn't in git, so a deploy publishes the latest data in R2; a new page's data must be published before
its first build. Each source's Dagster job (`dagster/README.md`) runs all of it, up to and including the
publish, but never deploys: run `npm run deploy` when you want the site to show new data.

| Page | `sources/` | dbt models (`dbt/models/`) |
|---|---|---|
| **Electricity transition** (`/energy/electricity-transition/`) | `energy/` | `owid-energy/` |
| **EU energy report** (`/energy/eurostat/`, 14 sections, 47 charts) | `eurostat/` | `eurostat-energy/` |
| **Anthropic Economic Index** (`/ai/anthropic-economic-index/`) | `anthropic-economic-index/` | `anthropic-economic-index/` |
| **AI data centers** (`/ai/ai-data-centers/`) | `epoch-ai-data-centers/` | `epoch-ai-data-centers/` |
| **The European AI adoption gap** (`/ai/european-ai-adoption-gap/`) | `eurostat-ai-adoption/` | `eurostat-ai-adoption/` |
| **Financial access** (`/fintech/financial-access/`) | `imf-financial-access/` | `imf-financial-access/` |
| **Global Findex** (`/fintech/global-findex/`) | `world-bank-findex/` | `world-bank-findex/` |
| **Cashless payments** (`/fintech/cashless-payments/`) | `bis-cpmi-payments/` | `bis-cpmi-payments/` |
| **Data Platforms Compared** (`/data-stack/data-platforms/`) | `data-platforms/`: the benchmark's run records in `s3://data-lab-curated/data-platforms/` | `data-platforms/`, through `data_platforms_job` |
| **Data Observability And Catalog** (`/data-stack/data-observability-and-catalog/`) | none: `dagster/data_lab_dagster/observability.py` writes `.data/data-observability/` | every source's, through Dagster |

`npm run sources` reads the parquet with the `DATALAB_S3_*` variables and `publish_data.py` writes R2 with
`CLOUDFLARE_ACCOUNT_ID` and `R2_*`, both from the repo's `.env`. To try queries without re-reading the
marts, `npm run sources -- --cached <source>` reuses the tables the last run cached in
`.cache/<source>.duckdb` (not in git). `npm run dev` serves `/lab-data/` itself (`scripts/lab-data.mjs`, wired in
`vite.config.js` and `src/hooks.server.js`): a file in `.data/` when you have one, so what you just ran shows without
publishing it, else R2's. A build always reads R2. `VITE_DATA_URL` points the site at another copy of the data.

The Electricity transition and EU energy pages are also Evidence pages (`bi/evidence`), which still
read their own sources. **Static BI as code** (`/data-stack/static-bi/`) compares this app with the Evidence,
Observable and marimo builds of the Electricity transition page; its content and load measurements are in
`src/routes/data-stack/static-bi/tools.js` (re-measure after upgrading a tool). **Data Observability And Catalog** (`/data-stack/data-observability-and-catalog/`) is Dagster's lineage view as a static page: `npm run observability`
at the repo root exports the asset graph, the latest materializations, check results and runs from the Dagster definitions and
instance, `npm run publish -- data-observability` publishes them (`npm run observability:publish` does both, and every job run on GitHub Actions ends with it); its graph layout and asset cards are ported from Dagster's UI
(`graph-layout.js`, `LineageGraph.svelte`, Apache 2.0). Every dashboard whose card names its Dagster groups (`groups` in
`src/lib/cards.js`) gets its slice of that export: two lines under its title (data status: latest materialization, assets, checks passed;
data catalog: sources, models, tests, macros, summed over its groups) linking to the Data Status and Data Catalog sections the
root layout adds at its bottom (`src/routes/+layout.server.js` slices it at build time, `PipelineSections.svelte` draws it).
**The Self-Hosted Data Stack**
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
| `sources/<source>/<query>.sql` (source queries) | `sources/<source>/tables/<name>.sql` | The source's dbt marts (`read_parquet` from `data-lab-curated`), loaded first (in parallel) as table `<name>` and not exported |
| `sources/<source>/connection.yaml` | `sources/<source>/connection.sql` | Runs next, in the same in-memory DuckDB: loads files, defines shared tables and views (the Evidence page's shared queries) |
| the SQL blocks in a page | `sources/<source>/<page>/[<section>/]<query>.sql` | One query per result the page draws -> `.data/<source>/<page>/.../<query>.json` |
| `source-data/` (committed query results) | `lab-data/` in R2 (published JSON, not in git) | What `dev` and `build` read (`src/lib/data.js`); the build never needs DuckDB or the source files |
| `pages/<topic>/<page>/index.md` | `src/routes/<topic>/<page>/+page.svelte` (+ `+page.js` loads its JSON) | One folder per page, with its card images `thumbnail.png` / `thumbnail-dark.png` |
| `components/` | `src/lib/` | `OnThisPage` (the dashboards' sticky "On this page" column on wide screens, built from their `h2`/`h3` headings), `PageTitle` (a page's `<h1>` and tab title, "<title> · Stefan Zhelev", from its card in `cards.js`), `Chart` (ECharts, 16:9) and `DataTable`, both with save-image and download-data buttons on hover (`ExportButtons`, `export.js`), `charts.js` (line, stacked area and bar chart options from a wide table, with fixed colours per series name), `BigValue`, `Dropdown`, `ButtonGroup`, and the home page's `Gallery` (topic and technology filters, `PillRow`, `GalleryCard`); the cards are in `cards.js`, the technologies and their icons in `stack.js` |
| `static/` | `static/` | Favicons, logo, default card images |

SQL paths are relative to `bi/static-html/`.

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
