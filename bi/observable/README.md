# Observable

[Observable Framework](https://observablehq.com/framework/) (v1.13) versions of the marimo
dashboards, published at [stefanzhelev.com/observable/](https://stefanzhelev.com/observable/).
Same files (`https://data.stefanzhelev.com/lab-input/`, uploaded with `bi/publish_input.py`) and the same SQL as `bi/marimo` and `bi/evidence`.

| Path | What |
|---|---|
| `observablehq.config.js` | base `/observable/`, dark theme, Stefan Zhelev header, sidebar, no footer; `.py` loaders run with the repo's uv environment |
| `src/data/*.parquet.py` | data loaders: DuckDB reads the CSVs from R2 (`lab-input/`) at build time (orders and customers as raw text, like `bi/evidence/sources`) |
| `src/index.md` | card gallery (cards show a letter, no screenshots) |
| `src/practice/customer-orders.md` | the cleaning SQL as DuckDB views, queried by ```` ```sql ```` blocks |
| `src/energy/electricity-transition.md`, `src/example.md` | the other two dashboards |

```bash
npm ci
npm run dev      # http://127.0.0.1:3000/observable/
npm run build    # dist/
```
