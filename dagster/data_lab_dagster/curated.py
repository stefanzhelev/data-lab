"""The curated parquet layer of a source's pipeline, as Dagster assets: one per mart.

Each mart in the lake is copied to s3://<DATALAB_S3_CURATED_BUCKET>/<folder>/mart/<name>.parquet, one file
at a path that doesn't change, read without the lake's catalog (the static-html pages read these files).
The copy is the dbt macro export_marts (dbt/macros/export_mart_parquet.sql), run with `dbt run-operation
--target prod` after the models are built, on the catalog as the lake step pushed it (lake.py).

The assets are keyed <schema>_curated/<name> (e.g. aei_curated/global_trends), each downstream of its
mart model, and can be materialized one at a time: only the selected files are rewritten.
"""

import json
from pathlib import Path

import dagster as dg
from dagster_dbt import DbtCliResource, get_asset_key_for_model

from data_lab_dagster import lake

LOG_PREFIX = "export_marts "  # the macro's log line per file: export_marts {"mart", "rows", "path"}


def curated_parquet_assets(
    *, folder: str, group: str, dbt_models: dg.AssetsDefinition, manifest_path: Path
) -> dg.AssetsDefinition:
    """The export step of the pipeline in dbt/models/<folder>/, for the marts under its mart/ folder."""
    manifest = json.loads(manifest_path.read_text())
    marts = {}  # short name (without <prefix>_mart_) -> mart model
    for node in manifest["nodes"].values():
        if node["resource_type"] == "model" and node["fqn"][1:3] == [folder, "mart"]:
            marts[node["name"].split("_mart_", 1)[1]] = node
    if not marts:
        raise ValueError(f"no mart models in dbt/models/{folder}/mart/")
    schema = next(iter(marts.values()))["config"]["schema"]
    key_prefix = f"{schema}_curated"

    specs = [
        dg.AssetSpec(
            key=[key_prefix, name],
            deps=[get_asset_key_for_model([dbt_models], node["name"])],
            description=f"{node['name']} as parquet: s3://data-lab-curated/{folder}/mart/{name}.parquet",
            group_name=group,
            kinds={"s3", "parquet"},
        )
        for name, node in sorted(marts.items())
    ]

    @dg.multi_asset(name=key_prefix, specs=specs, can_subset=True)
    def _export(context: dg.AssetExecutionContext, dbt: DbtCliResource):
        selected = sorted(key.path[-1] for key in context.selected_asset_keys)
        args = {"folder": folder}
        if len(selected) < len(marts):
            args["marts"] = selected
        lake.pull(log=context.log.info)
        invocation = dbt.cli(
            ["run-operation", "export_marts", "--target", lake.DBT_TARGET, "--args", json.dumps(args)],
            manifest=manifest_path,
        )
        done = set()
        for event in invocation.stream_raw_events():
            message = event.raw_event.get("info", {}).get("msg", "")
            if not message.startswith(LOG_PREFIX):
                continue
            result = json.loads(message.removeprefix(LOG_PREFIX))
            context.log.info(f"{result['mart']}: {result['rows']} rows -> {result['path']}")
            done.add(result["mart"])
            yield dg.MaterializeResult(
                asset_key=[key_prefix, result["mart"]],
                metadata={"path": dg.MetadataValue.path(result["path"]), "dagster/row_count": result["rows"]},
            )
        if missing := set(selected) - done:
            raise dg.Failure(f"export_marts wrote no file for {sorted(missing)}")

    return _export
