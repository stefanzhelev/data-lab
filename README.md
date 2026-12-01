# Data Lab

Small data projects built in several BI tools side by side (marimo, Evidence, Jupyter, Observable),
from the same files in `data/input/`. The Evidence site is the home page of
[lab.stefanzhelev.com](https://lab.stefanzhelev.com); the marimo notebooks are published as a static
gallery with [barnacles](https://github.com/stefanzhelev/barnacles) at `/marimo/`.

| Path | Purpose |
|---|---|
| `bi/` | One folder per BI tool, so the same data can be built and compared in each |
| `bi/marimo/` | The barnacles gallery: `marimo.yaml` and `notebooks/` (sub-folders `practice/` and `energy/` become gallery sections; as if created with `cd bi && barnacles init marimo`) |
| `bi/evidence/` | [Evidence](https://github.com/evidence-dev/evidence) (open-source, v40) pages: the Electricity transition dashboard (same files and SQL as its marimo version) and the EU energy report on Eurostat data, dark by default, published at the root, [`/`](https://lab.stefanzhelev.com/). The index page is a card gallery (`components/GalleryCard.svelte`). Each page is a folder, `pages/<topic>/<page>/`, holding `index.md` and its card images `thumbnail.png` and `thumbnail-dark.png` (made with `bi/thumbnails.py` and committed; pages without them get the defaults in `static/`, which have the same names so they can be copied into a new page's folder) |
| `bi/svelte/` | A plain [SvelteKit](https://svelte.dev/docs/kit) app with the same two dashboards as `bi/evidence` (Electricity transition, EU energy report): DuckDB turns the SQL in `sources/` into small JSON files (`npm run sources`, committed in `static/data/`), ECharts draws them, no SQL runs in the browser (dropdowns and buttons fetch precomputed per-value files). Same folder structure as `bi/evidence`; not deployed yet; see [`bi/svelte/README.md`](bi/svelte/README.md) |
| `bi/jupyter/` | Jupyter notebooks (not in the gallery): the orders pipeline in pandas (`practice_pandas`) and DuckDB (`practice_duckdb`), a timed `pipeline` exercise with its tests in `test_pipeline.py`, and `test_unittest`, a scratch test of `unittest` |
| `bi/observable/` | [Observable Framework](https://observablehq.com/framework/) (v1.13) versions of the same three dashboards (same files, same SQL), dark, published at [`/observable/`](https://lab.stefanzhelev.com/observable/); see [`bi/observable/README.md`](bi/observable/README.md) |
| `bi/thumbnails.py` | Screenshots pages of the Evidence or SvelteKit build (by hand, into each page's folder) or the Observable build (in CI) for the index-page cards |
| `data/input/` | Small source files (CSV etc.) the notebooks read; sources and licences in [`data/input/README.md`](data/input/README.md) |
| `data/output/` | Small files the notebooks produce |
| `infra/` | OpenTofu for Cloudflare and GitHub (see [`infra/README.md`](infra/README.md)) |

The Electricity transition notebook also has an Evidence page, `/energy/electricity-transition/`, and each
notebook has an Observable Framework version under `/observable/`,
built from `bi/observable/src/<folder>/<slug>.md` (folders mirror `bi/marimo/notebooks/`).

| Notebook | What it shows | Mode |
|---|---|---|
| [Customer orders](bi/marimo/notebooks/practice/customer_orders.py) (`practice/`) | Cleaning, quarantining and reconciling a deliberately messy orders feed with DuckDB | `html` (runs at build time) |
| [Electricity transition](bi/marimo/notebooks/energy/energy.py) (`energy/`) | Who is moving off fossil electricity? OWID energy data in 6 charts | `html-wasm` (runs in the browser) |
| [Example](bi/marimo/notebooks/example.py) | The barnacles starter notebook | `html-wasm` (runs in the browser) |

Notebooks that read from `data/` use `mode: html` in `marimo.yaml`: they run once at build time
on your machine. A `html-wasm` notebook runs in the browser and only gets files placed in a
`public/` folder next to it, so `energy.py` reads `data/input/` locally and fetches the same file
from GitHub (`main`) in the browser.

## Run locally

```bash
uv sync                               # barnacles, marimo, duckdb, ruff
uv run barnacles serve bi/marimo      # build and serve the gallery at http://127.0.0.1:8000
uv run barnacles edit bi/marimo       # open the notebooks in the marimo editor
uv run barnacles build bi/marimo      # build into bi/marimo/dist/

cd bi/evidence && npm ci && npm run sources && npm run dev   # the Evidence site (http://localhost:3000/); commit source-data/ to deploy new data
cd bi/observable && npm ci && npm run dev                    # the Observable site (http://127.0.0.1:3000/observable/)
cd bi/svelte && npm ci && npm run sources && npm run dev     # the SvelteKit app (http://localhost:5173/); commit static/data/

uv run --group jupyter jupyter lab    # the notebooks in bi/jupyter/
uv run --group jupyter jupyter execute bi/jupyter/practice_pandas.ipynb   # run one top to bottom
```

The Jupyter notebooks read `data/input/` and write to `data/output/<notebook>/`, wherever they're started from.

Barnacles exports notebooks in this environment, so a package a notebook imports also goes in
`pyproject.toml`'s `dev` group (as well as the notebook's own `# /// script` header).

## CI/CD

| Workflow | Runs on | Does |
|---|---|---|
| [`ci.yml`](.github/workflows/ci.yml) | every pull request and push to `main` (except changes only under `infra/` or `dagster/`) | ruff; `marimo check` on `bi/marimo/notebooks`; runs the Jupyter notebooks in `bi/jupyter` (their tests must pass); builds the barnacles gallery from `bi/marimo` (without notebook screenshots), the Evidence site from `bi/evidence` and the Observable Framework site from `bi/observable` in parallel jobs, with no browser installed (Evidence's card images are committed, made by hand with `bi/thumbnails.py evidence`). Evidence builds from the query results committed in `bi/evidence/source-data/`, so CI never calls the source APIs |
| | push to `main` only | deploys the result to Cloudflare Pages (`stefanzhelev-datalab`) at [lab.stefanzhelev.com](https://lab.stefanzhelev.com) |
| [`infra.yml`](.github/workflows/infra.yml) | changes under `infra/` | `tofu fmt` and `tofu validate` only; `tofu apply` runs locally (see [`infra/README.md`](infra/README.md)) |

What ends up where on lab.stefanzhelev.com:

| Path | From |
|---|---|
| `/` | the Evidence site (`bi/evidence`, no `basePath`): the card gallery |
| `/<topic>/<page>/` | the Evidence pages (`bi/evidence/pages/<topic>/<page>/index.md`) |
| `/marimo/` | the barnacles gallery (`bi/marimo/marimo.yaml`) |
| `/marimo/notebooks/[<folder>/]<slug>/` | each notebook in `bi/marimo/notebooks/`, e.g. `/marimo/notebooks/practice/customer-orders/` |
| `/observable/` | the Observable Framework site (`bi/observable`, `base: /observable/`): an index page |
| `/observable/[<folder>/]<slug>` | one Observable page per marimo notebook (`bi/observable/src/`, same folders and slugs) |

Cloudflare Pages rejects files over 25 MiB, so the deploy job moves the DuckDB-WASM files that
Evidence and Observable Framework bundle to `data.stefanzhelev.com/lab-assets/<path>` (R2) and points
the sites at them. Old links (`/evidence/…`, `/notebooks/…`) are redirected by
`bi/evidence/static/_redirects`. `bi/jupyter` is not published.

## Licence

Code: [MIT](LICENSE). Data: see [`data/input/README.md`](data/input/README.md) (synthetic orders data and Our World in Data, both CC BY 4.0).
