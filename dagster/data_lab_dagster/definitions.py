"""The Dagster definitions: a smoke-test job that only logs, the smoke-test dbt models in ../dbt as
assets, one pipeline per data source (pipeline.py: raw -> lake -> curated -> page data), and the data
platforms benchmark (platforms.py: data_platforms_job, one partition per platform).

Run from the dagster/ folder:
    dagster job execute -m data_lab_dagster.definitions -j smoke_job
    dagster job execute -m data_lab_dagster.definitions -j dbt_job
    dagster job execute -m data_lab_dagster.definitions -j <group>_job   # e.g. anthropic_economic_index_job
    dagster job execute -m data_lab_dagster.definitions -j <group>_job --tags '{"snapshot": "2026-12-05"}'
    dagster job execute -m data_lab_dagster.definitions -j data_platforms_job --tags '{"dagster/partition": "duckdb"}'
"""

import os
import platform
import sys

import dagster as dg
from dagster_dbt import DbtCliResource, dbt_assets

from data_lab_dagster import platforms
from data_lab_dagster.pipeline import Source, build, dbt_project

dbt_project.prepare_if_dev()  # parses the manifest under `dagster dev`; CI runs `dbt parse` first

# Every data source. The group is also set on its dbt models (dbt_project.yml), so the whole pipeline
# is one group in the lineage, and names its job, <group>_job.
SOURCES = [
    Source("anthropic-economic-index", "anthropic_economic_index", "Anthropic Economic Index"),
    Source("epoch-ai-data-centers", "epoch_ai_data_centers", "Epoch AI data centers"),
    Source("eurostat-ai-adoption", "eurostat_ai_adoption", "Eurostat AI adoption"),
    Source("imf-financial-access", "imf_financial_access", "IMF Financial Access Survey"),
    Source("world-bank-findex", "world_bank_findex", "World Bank Global Findex"),
    Source("bis-cpmi-payments", "bis_cpmi_payments", "BIS CPMI payment statistics"),
    Source("owid-energy", "owid_energy", "Our World in Data energy", pages="energy"),
    Source("eurostat-energy", "eurostat_energy", "Eurostat energy (EU energy report)", pages="eurostat"),
]


@dg.op
def say_hello(context: dg.OpExecutionContext) -> str:
    where = "GitHub Actions" if os.getenv("GITHUB_ACTIONS") else platform.node()
    context.log.info(f"Hello from {where}, run {context.run_id}")
    # These go to the compute logs (the S3 bucket), not the event log (Postgres).
    print(f"stdout: running on {where} with Python {sys.version.split()[0]}")
    print("stderr: a line on stderr, to check both log files upload", file=sys.stderr)
    return where


@dg.job
def smoke_job():
    say_hello()


# Only the two smoke-test models (models/numbers*.sql, group smoke); the sources' models are in their pipelines.
@dbt_assets(manifest=dbt_project.manifest_path, select="numbers numbers_summary")
def dbt_models(context: dg.AssetExecutionContext, dbt: DbtCliResource):
    yield from dbt.cli(["build"], context=context).stream()


dbt_job = dg.define_asset_job("dbt_job", selection=dg.AssetSelection.assets(dbt_models))

pipelines = [build(source) for source in SOURCES]

defs = dg.Definitions(
    jobs=[smoke_job, dbt_job, *(job for _, job in pipelines), platforms.job],
    assets=[dbt_models, *(asset for assets, _ in pipelines for asset in assets), *platforms.assets],
    resources={"dbt": DbtCliResource(project_dir=dbt_project)},
)
