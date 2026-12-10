"""One data source, end to end: raw -> lake -> curated -> page data. Every source is built the same way.

For the source in dbt/models/<folder>/ (models prefixed <prefix>_, in schema <prefix>), one job,
<group>_job, of four steps:

1. raw (<prefix>_raw/<table>, keyed like the dbt source <prefix>_raw): dbt/scripts/<prefix>_cache_raw.py
   copies the source's files, byte for byte, to s3://data-lab-raw/<folder>/<snapshot or commit>/. Once a
   file is there, every later step can be replayed from it.
2. lake (<prefix>/<model>): the dbt models, `dbt build --target prod`: each one parquet in
   s3://data-lab-curated/<folder>/lake/<model>/ and a view over it in schema <prefix> of the lake's catalog,
   a DuckDB file of views only at s3://data-lab-curated/catalog/lake.duckdb (lake.py), pulled before the
   build and pushed after it. Any DuckDB attaches the catalog read only and queries every source.
3. curated (<prefix>_curated/<mart>): each mart copied to s3://data-lab-curated/<folder>/mart/<mart>.parquet,
   the files the pages read (curated.py).
4. page data (static_html/<pages>): `npm run sources -- <pages>` turns the parquet into the JSON the
   static-html pages draw, and bi/static-html/scripts/publish_data.py replaces lab-data/<pages>/ in R2
   with it. The site picks it up on its next deploy (`npm run deploy`, by hand). If any step fails, R2
   keeps the last good JSON.

Raw snapshots: a source whose dbt project has a var <prefix>_snapshot is replaced in place upstream,
so its cache is keyed by date: the day the run was created (UTC), so all steps agree on it even past
midnight, or the run's `snapshot` tag (YYYY-MM-DD) to rebuild from an earlier one. A source without
it is pinned in dbt_project.yml (the Anthropic Economic Index's aei_commit) and always rebuilds that.

Environment: DATALAB_S3_* (the raw and curated buckets, the lake's data and catalog), and for
step 4 CLOUDFLARE_ACCOUNT_ID, R2_ACCESS_KEY_ID, R2_SECRET_ACCESS_KEY (R2) and Node with
bi/static-html's packages installed (npm ci). See ../README.md.
"""

import datetime as dt
import json
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

import dagster as dg
import yaml
from dagster_dbt import DbtCliResource, DbtProject, dbt_assets

from data_lab_dagster import lake as duckdb_lake
from data_lab_dagster.curated import curated_parquet_assets

REPO = Path(__file__).resolve().parents[2]
DBT_DIR = REPO / "dbt"
STATIC_HTML = REPO / "bi" / "static-html"

dbt_project = DbtProject(project_dir=DBT_DIR, profiles_dir=DBT_DIR)


@dataclass(frozen=True)
class Source:
    folder: str  # dbt/models/<folder>/, the buckets' <folder>/
    group: str  # the Dagster asset group (also set on the dbt models, dbt_project.yml) and <group>_job
    title: str  # for the job's description
    pages: str = ""  # bi/static-html/sources/<pages>/ and lab-data/<pages>/ in R2, when not <folder>

    @property
    def page_source(self) -> str:
        return self.pages or self.folder


def run_logged(context: dg.AssetExecutionContext, cmd: list[str], cwd: Path, what: str) -> None:
    """Run one of our own commands, its stdout to the step's log; fail the step with its stderr."""
    result = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, check=False)  # noqa: S603
    for line in result.stdout.splitlines():
        context.log.info(line)
    if result.returncode != 0:
        raise dg.Failure(f"{what} failed", metadata={"stderr": (result.stderr or result.stdout)[-4000:]})


def build(source: Source) -> tuple[list[dg.AssetsDefinition], object]:
    """The source's assets and its job (an unresolved asset job, as dg.define_asset_job returns)."""
    manifest = json.loads(dbt_project.manifest_path.read_text())
    models = [n for n in manifest["nodes"].values() if n["resource_type"] == "model" and n["fqn"][1] == source.folder]
    if not models:
        raise ValueError(f"no dbt models in dbt/models/{source.folder}/ (run `dbt parse`?)")
    prefix = models[0]["config"]["schema"]  # aei, euai, ...: the models' prefix and schema
    raw_tables = {
        s["name"]: s["description"] for s in manifest["sources"].values() if s["source_name"] == f"{prefix}_raw"
    }
    cache_script = DBT_DIR / "scripts" / f"{prefix}_cache_raw.py"
    snapshot_var = f"{prefix}_snapshot"
    dated = snapshot_var in yaml.safe_load((DBT_DIR / "dbt_project.yml").read_text())["vars"]

    def snapshot_of(context: dg.AssetExecutionContext) -> str | None:
        """The run's raw snapshot: its `snapshot` tag, or the day (UTC) the run was created; None if pinned."""
        if not dated:
            return None
        tagged = context.run.tags.get("snapshot")
        if tagged:
            return dt.date.fromisoformat(tagged).isoformat()
        record = context.instance.get_run_record_by_id(context.run_id)
        created = record.create_timestamp if record else dt.datetime.now(dt.UTC)
        return created.astimezone(dt.UTC).date().isoformat()

    # 1. raw
    @dg.multi_asset(
        name=f"{prefix}_raw",
        specs=[
            dg.AssetSpec(key=[f"{prefix}_raw", table], description=description, group_name=source.group, kinds={"s3"})
            for table, description in sorted(raw_tables.items())
        ],
    )
    def raw(context: dg.AssetExecutionContext):
        snapshot = snapshot_of(context)
        args = ["--snapshot", snapshot] if snapshot else []
        run_logged(context, [sys.executable, str(cache_script), *args], REPO, f"{cache_script.name} {' '.join(args)}")
        for table in raw_tables:
            yield dg.MaterializeResult(
                asset_key=[f"{prefix}_raw", table], metadata={"snapshot": snapshot} if snapshot else {}
            )

    # 2. lake
    @dbt_assets(manifest=dbt_project.manifest_path, select=f"data_lab.{source.folder}", name=f"{prefix}_dbt_models")
    def lake(context: dg.AssetExecutionContext, dbt: DbtCliResource):
        # The catalog without this source's views; dbt creates them again, and only a passing build is pushed.
        duckdb_lake.pull(drop_schema=prefix, log=context.log.info)
        args = ["build", "--target", duckdb_lake.DBT_TARGET]
        snapshot = snapshot_of(context)
        if snapshot:
            context.log.info(f"building {source.folder} from raw snapshot {snapshot}")
            args += ["--vars", json.dumps({snapshot_var: snapshot})]
        yield from dbt.cli(args, context=context).stream()
        duckdb_lake.push(log=context.log.info)

    # 3. curated
    curated = curated_parquet_assets(
        folder=source.folder, group=source.group, dbt_models=lake, manifest_path=dbt_project.manifest_path
    )

    # 4. page data
    pages = source.page_source

    @dg.asset(
        key=["static_html", pages],
        deps=list(curated.keys),
        group_name=source.group,
        kinds={"json"},
        description=f"The JSON the static-html pages of sources/{pages}/ draw, in R2 under lab-data/{pages}/.",
    )
    def page_data(context: dg.AssetExecutionContext) -> dg.MaterializeResult:
        npm = shutil.which("npm")
        if not npm or not (STATIC_HTML / "node_modules").is_dir():
            raise dg.Failure("needs Node and bi/static-html's packages: run `npm ci` in bi/static-html")
        run_logged(context, [npm, "run", "sources", "--", pages], STATIC_HTML, "npm run sources")
        publish = STATIC_HTML / "scripts" / "publish_data.py"
        run_logged(context, [sys.executable, str(publish), pages], REPO, "publish_data.py")
        files = list((STATIC_HTML / ".data" / pages).rglob("*.json"))
        return dg.MaterializeResult(
            metadata={
                "files": len(files),
                "url": dg.MetadataValue.url(f"https://data.stefanzhelev.com/lab-data/{pages}/"),
            }
        )

    job = dg.define_asset_job(
        f"{source.group}_job",
        selection=dg.AssetSelection.assets(raw, lake, curated, page_data),
        description=f"{source.title}: cache the raw files, build them into the lake (parquet in S3, views in "
        "its DuckDB catalog), export the marts to parquet and publish the pages' JSON to R2.",
    )
    return [raw, lake, curated, page_data], job
