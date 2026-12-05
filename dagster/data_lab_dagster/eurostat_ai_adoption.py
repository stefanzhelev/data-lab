"""Eurostat AI adoption: cache Eurostat's datasets, then build the dbt models into DuckLake.

Two steps, one job (eurostat_ai_adoption_job):

1. euai_raw: dbt/scripts/euai_cache_raw.py copies the three datasets and their code lists, byte for
   byte, to s3://data-lab-raw/eurostat-ai-adoption/<snapshot>/ (a snapshot already cached is kept).
   Its asset keys are the dbt sources' ([euai_raw, <table>]), so the dbt models depend on it.
2. the dbt models in dbt/models/eurostat-ai-adoption/, built with `--target lake`: every table goes
   to the DuckLake `lake` (catalog in the Neon database ducklake, schema eurostat_ai_adoption; data
   under s3://data-lab-curated/eurostat-ai-adoption/lake/), and the marts are also copied to
   s3://data-lab-curated/eurostat-ai-adoption/mart/<name>.parquet.

The snapshot is the date the run was created (UTC), so both steps agree on it, even past midnight. Tag
a run with euai_snapshot=YYYY-MM-DD to rebuild from an earlier snapshot instead.

Needs DATALAB_S3_ENDPOINT, DATALAB_S3_REGION, DATALAB_S3_ACCESS_KEY, DATALAB_S3_SECRET_ACCESS_KEY (the
buckets; DATALAB_S3_RAW_BUCKET and DATALAB_S3_CURATED_BUCKET override data-lab-raw and data-lab-curated) and
DUCKLAKE_DB_HOST, DUCKLAKE_DB_USERNAME, DUCKLAKE_DB_PASSWORD (the catalog; DUCKLAKE_DB_NAME overrides
ducklake): see ../README.md.
"""

import datetime as dt
import json
import subprocess
import sys
from pathlib import Path

import dagster as dg
from dagster_dbt import DbtCliResource, DbtProject, dbt_assets

DBT_DIR = Path(__file__).resolve().parents[2] / "dbt"
CACHE_SCRIPT = DBT_DIR / "scripts" / "euai_cache_raw.py"
SELECT = "data_lab.eurostat-ai-adoption"

dbt_project = DbtProject(project_dir=DBT_DIR, profiles_dir=DBT_DIR)

# The tables of the dbt source euai_raw (models/eurostat-ai-adoption/sources/_euai_sources.yml).
RAW_TABLES = {
    "isoc_eb_ai": "Enterprises using AI by size class (Eurostat isoc_eb_ai), gzipped SDMX-CSV.",
    "isoc_eb_ain2": "Enterprises using AI by NACE Rev. 2 sector (Eurostat isoc_eb_ain2), gzipped SDMX-CSV.",
    "isoc_ai_iaiu": "Individuals using generative AI tools (Eurostat isoc_ai_iaiu), gzipped SDMX-CSV.",
    "codelists": "Eurostat code lists labelling the datasets' dimensions, one TSV each.",
}


def snapshot_of(context: dg.AssetExecutionContext) -> str:
    """The run's snapshot date: its euai_snapshot tag, or the day (UTC) the run was created."""
    tagged = context.run.tags.get("euai_snapshot")
    if tagged:
        return dt.date.fromisoformat(tagged).isoformat()
    record = context.instance.get_run_record_by_id(context.run_id)
    created = record.create_timestamp if record else dt.datetime.now(dt.UTC)
    return created.astimezone(dt.UTC).date().isoformat()


@dg.multi_asset(
    specs=[
        dg.AssetSpec(
            key=["euai_raw", table],
            description=description,
            group_name="eurostat_ai_adoption",
            kinds={"s3"},
        )
        for table, description in RAW_TABLES.items()
    ],
)
def euai_raw(context: dg.AssetExecutionContext):
    snapshot = snapshot_of(context)
    # Our own script, run with this interpreter; the snapshot is a date it validates.
    result = subprocess.run(  # noqa: S603
        [sys.executable, str(CACHE_SCRIPT), "--snapshot", snapshot],
        capture_output=True,
        text=True,
        check=False,
    )
    for line in result.stdout.splitlines():
        context.log.info(line)
    if result.returncode != 0:
        raise dg.Failure(
            f"euai_cache_raw.py failed for snapshot {snapshot}",
            metadata={"stderr": result.stderr[-4000:]},
        )
    for table in RAW_TABLES:
        yield dg.MaterializeResult(asset_key=["euai_raw", table], metadata={"snapshot": snapshot})


@dbt_assets(manifest=dbt_project.manifest_path, select=SELECT, name="euai_dbt_models")
def euai_dbt_models(context: dg.AssetExecutionContext, dbt: DbtCliResource):
    snapshot = snapshot_of(context)
    context.log.info(f"building the Eurostat AI adoption models from snapshot {snapshot} into DuckLake")
    args = ["build", "--target", "lake", "--vars", json.dumps({"euai_snapshot": snapshot})]
    yield from dbt.cli(args, context=context).stream()


eurostat_ai_adoption_job = dg.define_asset_job(
    "eurostat_ai_adoption_job",
    selection=dg.AssetSelection.assets(euai_raw, euai_dbt_models),
    description="Cache Eurostat's AI adoption datasets, build them into DuckLake and export the marts to parquet.",
)
