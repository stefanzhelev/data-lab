"""The Dagster definitions: a smoke-test job that only logs, the smoke-test dbt models in ../dbt as
assets, and the Eurostat AI adoption pipeline (eurostat_ai_adoption.py).

Run from the dagster/ folder:
    dagster job execute -m data_lab_dagster.definitions -j smoke_job
    dagster job execute -m data_lab_dagster.definitions -j dbt_job
    dagster job execute -m data_lab_dagster.definitions -j eurostat_ai_adoption_job
"""

import os
import platform
import sys
from pathlib import Path

import dagster as dg
from dagster_dbt import DbtCliResource, DbtProject, dbt_assets

from data_lab_dagster.eurostat_ai_adoption import euai_dbt_models, euai_raw, eurostat_ai_adoption_job

DBT_DIR = Path(__file__).resolve().parents[2] / "dbt"

dbt_project = DbtProject(project_dir=DBT_DIR, profiles_dir=DBT_DIR)
dbt_project.prepare_if_dev()  # parses the manifest under `dagster dev`; CI runs `dbt parse` first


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


# The Anthropic Economic Index and Epoch AI data center models read and write the Hugging Face S3
# buckets data-lab-raw and data-lab-curated and run with dbt alone (their README.md under dbt/models/), and the Eurostat AI adoption
# models have their own job, so they're all left out of the smoke test.
@dbt_assets(
    manifest=dbt_project.manifest_path,
    exclude="data_lab.anthropic-economic-index data_lab.epoch-ai-data-centers data_lab.eurostat-ai-adoption",
)
def dbt_models(context: dg.AssetExecutionContext, dbt: DbtCliResource):
    yield from dbt.cli(["build"], context=context).stream()


dbt_job = dg.define_asset_job("dbt_job", selection=dg.AssetSelection.assets(dbt_models))

defs = dg.Definitions(
    jobs=[smoke_job, dbt_job, eurostat_ai_adoption_job],
    assets=[dbt_models, euai_raw, euai_dbt_models],
    resources={"dbt": DbtCliResource(project_dir=dbt_project)},
)
