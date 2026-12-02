# Anthropic Economic Index

```sh
# build only the AEI models (from the repo root)
cd dbt && uv run --group dbt dbt build --select anthropic-economic-index

# rebuild one model and everything downstream of it
cd dbt && uv run --group dbt dbt build --select aei_calc_onet_tasks+

# only the marts (and their parquet export), reusing the sources already in target/data_lab.duckdb
cd dbt && uv run --group dbt dbt build --select anthropic-economic-index.mart

# new release: first update COMMIT/FILES in dbt/scripts/aei_cache_raw.py and aei_commit in dbt/dbt_project.yml
uv run --group dbt python dbt/scripts/aei_cache_raw.py
cd dbt && uv run --group dbt dbt build --select anthropic-economic-index

# refresh the static-html page
cd bi/static-html && npm run sources -- anthropic-economic-index
```
