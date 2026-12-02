# Anthropic Economic Index

```sh
# build (from the repo root)
cd dbt && uv run --group dbt dbt build

# new release: first update COMMIT/FILES in dbt/scripts/aei_cache_raw.py and aei_commit in dbt/dbt_project.yml
uv run --group dbt python dbt/scripts/aei_cache_raw.py
cd dbt && uv run --group dbt dbt build

# refresh the static-html page
cd bi/static-html && npm run sources -- anthropic-economic-index
```
