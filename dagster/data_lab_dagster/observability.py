"""Export the Dagster lineage and its latest state as static JSON, for the Data Observability And Catalog page.

What Dagster's UI shows live, written as files the static-html site can draw without Dagster running:
the asset graph (from the code, `defs`) and, from the instance (run history and event logs in Neon),
each asset's last materialization, its checks (the dbt tests) and the latest runs. A snapshot: the page
shows the state as of the last export.

    cd dagster && python -m data_lab_dagster.observability      # -> bi/static-html/.data/data-observability/
    npm run observability                                       # the same from the repo root, then publish:
    npm run publish -- data-observability
    npm run observability:publish                               # both

Every run of the Dagster and Data platforms workflows on GitHub Actions ends with both, so R2 has the
state after each run, and `npm run deploy` shows it.

Every file is a table, {"columns": [...], "rows": [[...], ...]}, like the ones scripts/sources.mjs
writes (bi/static-html/src/lib/data.js reads them):

- assets.json   one row per asset: its key, group, layer, kinds, upstream keys and latest state, and the
                rest of what Dagster's asset cards show: latest event, partitions, automation
                (automation condition, schedules and sensors)
- groups.json   one row per asset group: its title, job and the job's last run
- sql.json      the SQL, by asset or catalog id: the dbt models' (dagster-dbt puts it in their
                descriptions), and the singular tests' and macros' for the catalog
- catalog.json  one row per dbt definition, from the dbt manifest: every model, source, test and the
                project's own macros, with its source group, description, columns and dependencies,
                for the page's searchable catalog
- checks.json   one row per asset check: its asset and latest result
- runs.json     the latest runs of every job
- meta.json     when the export ran, the Dagster version and the counts

Needs DAGSTER_HOME (the instance) and the dbt manifest (`npm run dbt:parse`), as every Dagster command
here does; dagster/.envrc sets the first. With --no-instance it writes the graph alone, every asset
never materialized, e.g. without access to Neon.
"""

import argparse
import datetime as dt
import json
import os
import re
import textwrap
from pathlib import Path

import dagster as dg

from data_lab_dagster.definitions import SOURCES, defs
from data_lab_dagster.pipeline import dbt_project

REPO = Path(__file__).resolve().parents[2]
OUT = REPO / "bi" / "static-html" / ".data" / "data-observability"
RUNS = 200  # the latest runs to export, across jobs


def iso(ts: float | None) -> str | None:
    return dt.datetime.fromtimestamp(ts, dt.UTC).isoformat(timespec="seconds").replace("+00:00", "Z") if ts else None


def asset_id(key: dg.AssetKey) -> str:
    return key.to_user_string()  # "aei/aei_mart_global_trends", as the Dagster UI shows it


def layer(key: dg.AssetKey, kinds: set[str]) -> str:
    """Which of the four layers of a source (dagster/README.md) an asset is in."""
    top = key.path[0]
    if top.endswith("_raw"):
        return "raw"
    if top.endswith("_curated"):
        return "curated"
    if top == "static_html":
        return "page"
    return "lake" if "dbt" in kinds else "other"


def code_paths() -> dict[str, str]:
    """Where each asset is defined, by its id: a path in the repo, for a link to it on GitHub."""
    manifest = json.loads(dbt_project.manifest_path.read_text())
    paths = {}
    for node in manifest["nodes"].values():
        if node["resource_type"] == "model":
            paths[f"{node['config']['schema'] or 'main'}/{node['name']}"] = f"dbt/{node['original_file_path']}"
    for source in SOURCES:
        paths[f"static_html/{source.page_source}"] = f"bi/static-html/sources/{source.page_source}/"
    return paths


def code_path(key: dg.AssetKey, paths: dict[str, str]) -> str | None:
    top = key.path[0]
    if top.endswith("_raw"):
        return f"dbt/scripts/{top.removesuffix('_raw')}_cache_raw.py"
    if top.endswith("_curated"):
        return "dbt/macros/export_mart_parquet.sql"
    return paths.get(asset_id(key)) or paths.get(f"main/{key.path[-1]}")


def split_sql(description: str | None) -> tuple[str, str | None]:
    """dagster-dbt appends a model's SQL to its description: the text and the SQL, apart."""
    text, _, sql = (description or "").partition("#### Raw SQL:")
    sql = sql.strip().removeprefix("```sql").removesuffix("```").strip("\n")
    return text.strip(), (textwrap.dedent(sql).strip() or None)


def metadata_value(entry, name: str):
    """A value from an event's metadata, as plain JSON (None when absent)."""
    materialization = entry.asset_materialization if entry else None
    value = materialization.metadata.get(name) if materialization else None
    return getattr(value, "value", None)


def table(columns: list[str], rows: list[list]) -> dict:
    return {"columns": columns, "rows": rows}


def asset_jobs() -> dict[str, set[dg.AssetKey]]:
    """The assets each job materializes."""
    return {
        job.name: set(job.asset_layer.executable_asset_keys)
        for job in defs.resolve_all_job_defs()
        if not job.name.startswith("__") and job.asset_layer
    }


def jobs_by_group(graph, jobs: dict[str, set[dg.AssetKey]]) -> dict[str, str]:
    """The job that materializes each group's assets (the pipelines' <group>_job, the smoke dbt_job)."""
    groups = {}
    for name, keys in jobs.items():
        for key in keys:
            groups.setdefault(graph.get(key).group_name, name)
    return groups


def instigators(jobs: dict[str, set[dg.AssetKey]], running: set[str]) -> dict[dg.AssetKey, dict[str, list]]:
    """The schedules and sensors that start a job with each asset in it: [name, running] pairs."""
    repo = defs.get_repository_def()
    out: dict[dg.AssetKey, dict[str, list]] = {}
    for kind, items in (("schedules", repo.schedule_defs), ("sensors", repo.sensor_defs)):
        for item in items:
            names = [item.job_name] if kind == "schedules" else list(getattr(item, "job_names", []) or [])
            for job in names:
                for key in jobs.get(job, ()):
                    entry = out.setdefault(key, {"schedules": [], "sensors": []})
                    entry[kind].append([item.name, item.name in running])
    return out


def automation_label(node) -> str | None:
    """An asset's automation condition, by its label (or name), as Dagster's Automation row shows it."""
    condition = node.automation_condition
    if condition is None:
        return None
    return getattr(condition, "get_label", lambda: None)() or getattr(condition, "name", None) or "condition"


# The catalog: every dbt definition, from the manifest. Entries are grouped by source on the page, so
# each one gets the Dagster group of its source's folder (models/<folder>/, tests/<folder>/), and the
# project's macros a group by their file's prefix (euai_sdmx.sql -> euai -> eurostat_ai_adoption), or
# SHARED for the ones every source uses.
SHARED = "shared"
FOLDER_ORDER = ["sources", "staging", "calc", "intermediate", "mart"]
MACRO_DOC = re.compile(r"\{#-?(.*?)-?#\}\s*\{%-?\s*macro\s+(\w+)", re.S)


def model_id(node: dict) -> str:
    """A model's id: its asset key as Dagster shows it, <schema>/<name> (code_paths() does the same)."""
    return f"{node['config']['schema'] or 'main'}/{node['name']}"


def macro_docs(macros: list[dict]) -> dict[str, str]:
    """Each project macro's description: the {# ... #} comment just before it in its file."""
    docs = {}
    for path in sorted({m["original_file_path"] for m in macros}):
        text = (dbt_project.project_dir / path).read_text()
        for comment, name in MACRO_DOC.findall(text):
            docs[name] = textwrap.dedent(comment).strip()
    return docs


def leading_comment(sql: str | None) -> str:
    """The -- comment a SQL file starts with (after any {{ config() }}), as one text: the description of
    a singular test, or of a model without one in YAML."""
    lines = []
    for line in (sql or "").strip().splitlines():
        line = line.strip()
        if line.startswith("--"):
            lines.append(line.removeprefix("--").strip())
        elif lines or (line and not line.startswith("{{")):
            break
    return " ".join(lines)


def catalog(graph_ids: set[str]) -> tuple[dict, list[list]]:
    """catalog.json, and the SQL rows (singular tests, macros, models Dagster has none for) to add to sql.json."""
    manifest = json.loads(dbt_project.manifest_path.read_text())
    nodes, sources = manifest["nodes"], manifest["sources"]
    models = {uid: n for uid, n in nodes.items() if n["resource_type"] == "model"}

    # folder -> group, and schema prefix -> group, from the models' +meta
    folder_group, prefix_group = {}, {}
    for n in models.values():
        group = n["config"]["meta"].get("dagster", {}).get("group")
        if group and len(n["fqn"]) > 2:
            folder_group.setdefault(n["fqn"][1], group)
            prefix_group.setdefault(n["config"]["schema"] or "", group)
    prefix_group["plat"] = folder_group.get("data-platforms", "data_platforms")

    def ids(uids: list[str]) -> list[str]:
        out = []
        for uid in uids:
            if uid in models:
                out.append(model_id(models[uid]))
            elif uid in sources:
                out.append(f"{sources[uid]['source_name']}/{sources[uid]['name']}")
        return sorted(set(out))

    def folder(path: str) -> str:
        """The sub-folder of a source's folder a file is in: models/aei/mart/x.sql -> mart."""
        parts = Path(path).parts
        return parts[2] if len(parts) > 3 else ""

    def columns(node: dict) -> list[list]:
        return [[c["name"], c.get("description") or "", c.get("data_type")] for c in node["columns"].values()]

    rows, sql_rows = [], []
    for n in models.values():
        group = n["config"]["meta"].get("dagster", {}).get("group") or SHARED
        mid = model_id(n)
        rows.append(
            [
                mid,
                "model",
                n["name"],
                group,
                folder(n["original_file_path"]),
                f"{n['schema']}.{n['name']}",
                n["description"] or leading_comment(n.get("raw_code")),
                columns(n),
                ids(n["depends_on"]["nodes"]),
                sorted(
                    m.removeprefix("macro.data_lab.")
                    for m in n["depends_on"]["macros"]
                    if m.startswith("macro.data_lab.")
                ),
                None,
                None,
                None,
                f"dbt/{n['original_file_path']}",
                mid in graph_ids,
                sorted(n["config"].get("tags") or []),
            ]
        )
        if mid not in graph_ids and n.get("raw_code"):
            sql_rows.append([mid, n["raw_code"].strip()])

    for s in sources.values():
        sid = f"{s['source_name']}/{s['name']}"
        description = s["description"] or s.get("source_description") or ""
        location = (s.get("meta") or {}).get("external_location") or (s.get("config", {}).get("meta") or {}).get(
            "external_location"
        )
        rows.append(
            [
                sid,
                "source",
                s["name"],
                folder_group.get(s["fqn"][1], SHARED),
                "sources",
                f"{s['source_name']}.{s['name']}",
                description,
                columns(s),
                [],
                [],
                None,
                None,
                location,
                f"dbt/{s['original_file_path']}",
                sid in graph_ids,
                [],
            ]
        )

    for n in nodes.values():
        if n["resource_type"] != "test":
            continue
        meta = n.get("test_metadata")
        on = ids([n["attached_node"]] if n.get("attached_node") else n["depends_on"]["nodes"])
        on_uid = n.get("attached_node") or next(iter(n["depends_on"]["nodes"]), None)
        group = (
            models[on_uid]["config"]["meta"].get("dagster", {}).get("group")
            if on_uid in models
            else folder_group.get(n["fqn"][1])
            if len(n["fqn"]) > 2
            else None
        ) or SHARED
        kind = meta["name"] if meta else "singular"
        if meta:
            kwargs = {k: v for k, v in (meta.get("kwargs") or {}).items() if k not in ("model", "column_name")}
            description = n["description"] or f"{kind}" + (
                f" on {n['column_name']}" if n.get("column_name") else ""
            ) + (f" ({', '.join(f'{k}: {v}' for k, v in kwargs.items())})" if kwargs else "")
        else:
            description = n["description"] or leading_comment(n.get("raw_code"))
            sql_rows.append([f"test:{n['name']}", n["raw_code"].strip()])
        rows.append(
            [
                f"test:{n['name']}",
                "test",
                n["name"],
                group,
                "",
                None,
                description,
                [],
                on,
                [],
                kind,
                n.get("column_name"),
                None,
                f"dbt/{n['original_file_path']}",
                False,
                [],
            ]
        )

    project_macros = [m for m in manifest["macros"].values() if m["package_name"] == "data_lab"]
    docs = macro_docs(project_macros)
    for m in project_macros:
        # a dispatched implementation (snowflake__plat_raw) is described by its macro (plat_raw)
        base = m["name"].split("__")[-1]
        name_prefix, file_prefix = base.split("_")[0], Path(m["original_file_path"]).stem.split("_")[0]
        group = prefix_group.get(name_prefix) or prefix_group.get(file_prefix) or SHARED
        rows.append(
            [
                f"macro:{m['name']}",
                "macro",
                m["name"],
                group,
                "",
                None,
                m["description"] or docs.get(m["name"]) or docs.get(base, ""),
                [[a["name"], a.get("description") or "", a.get("type")] for a in m.get("arguments", [])],
                [],
                sorted(
                    d.removeprefix("macro.data_lab.")
                    for d in m["depends_on"]["macros"]
                    if d.startswith("macro.data_lab.")
                ),
                None,
                None,
                None,
                f"dbt/{m['original_file_path']}",
                False,
                [],
            ]
        )
        sql_rows.append([f"macro:{m['name']}", m["macro_sql"].strip()])

    rank = {"source": 0, "model": 1, "test": 2, "macro": 3}
    rows.sort(
        key=lambda r: (r[3], rank[r[1]], FOLDER_ORDER.index(r[4]) if r[4] in FOLDER_ORDER else len(FOLDER_ORDER), r[2])
    )
    columns_ = [
        "id",
        "type",
        "name",
        "group",
        "folder",
        "relation",
        "description",
        "columns",
        "depends_on",
        "macros",
        "test",
        "column",
        "location",
        "code",
        "in_graph",
        "tags",
    ]
    return table(columns_, rows), sql_rows


def export(use_instance: bool) -> dict[str, dict]:
    graph = defs.resolve_asset_graph()
    nodes = sorted(graph.asset_nodes, key=lambda n: asset_id(n.key))
    check_keys = sorted(graph.asset_check_keys, key=lambda k: (asset_id(k.asset_key), k.name))
    jobs = asset_jobs()
    group_jobs = jobs_by_group(graph, jobs)
    titles = {s.group: s.title for s in SOURCES}
    paths = code_paths()

    records, checks, runs, running = {}, {}, [], set()
    instance = None
    if use_instance:
        instance = dg.DagsterInstance.get()
        running = {s.name for s in instance.all_instigator_state() if s.status == dg.InstigatorStatus.RUNNING}
        records = {r.asset_entry.asset_key: r.asset_entry for r in instance.get_asset_records([n.key for n in nodes])}
        checks = instance.event_log_storage.get_latest_asset_check_execution_by_key(check_keys)
        runs = list(instance.get_run_records(limit=RUNS))

    # checks.json, and each asset's tally of them
    check_rows, tally = [], {}
    for key in check_keys:
        record = checks.get(key)
        status = record.status.value.lower() if record else None  # succeeded, failed, in_progress, ...
        evaluation = record.event.dagster_event.event_specific_data if record and record.event else None
        failed_rows = None
        if evaluation is not None:
            failed_rows = getattr(evaluation.metadata.get("dagster_dbt/failed_row_count"), "value", None)
            status = "passed" if evaluation.passed else "failed"
        check_rows.append(
            [
                asset_id(key.asset_key),
                key.name,
                status,
                iso(record.event.timestamp) if record and record.event else None,
                record.run_id if record else None,
                failed_rows,
            ]
        )
        t = tally.setdefault(key.asset_key, {"passed": 0, "failed": 0, "total": 0})
        t["total"] += 1
        if status in ("passed", "failed"):
            t[status] += 1

    triggers = instigators(jobs, running)

    # assets.json, and sql.json: the dbt models' SQL, apart, since only the details panel shows it
    asset_rows, sql_rows = [], []
    for node in nodes:
        entry = records.get(node.key)
        last = entry.last_materialization if entry else None
        failed = entry.last_failed_to_materialize_entry if entry else None
        if failed and (not last or failed.timestamp > last.timestamp):
            status = "failed"
        elif last:
            status = "materialized"
        else:
            status = "never"
        kinds = sorted(node.kinds)
        # Latest event: a materialization, or for an asset Dagster only observes, an observation
        latest = last if node.is_materializable else (entry.last_observation if entry else None)
        partitions_total = partitions_done = None
        if node.is_partitioned and node.partitions_def is not None:
            try:
                partitions_total = len(node.partitions_def.get_partition_keys(dynamic_partitions_store=instance))
            except Exception:  # noqa: BLE001  (a dynamic partition set without the instance)
                partitions_total = None
            if instance is not None:
                partitions_done = len(instance.get_materialized_partitions(node.key))
        trigger = triggers.get(node.key, {"schedules": [], "sensors": []})
        t = tally.get(node.key, {"passed": 0, "failed": 0, "total": 0})
        description, sql = split_sql(node.description)
        if sql:
            sql_rows.append([asset_id(node.key), sql])
        asset_rows.append(
            [
                asset_id(node.key),
                node.group_name,
                layer(node.key, node.kinds),
                kinds,
                description,
                code_path(node.key, paths),
                sorted(asset_id(k) for k in node.parent_keys),
                status,
                iso(last.timestamp) if last else None,
                last.run_id if last else None,
                metadata_value(last, "dagster/row_count"),
                iso(failed.timestamp) if failed else None,
                t["passed"],
                t["failed"],
                t["total"],
                node.is_materializable,
                ("materialization" if node.is_materializable else "observation") if latest else None,
                iso(latest.timestamp) if latest else None,
                node.is_partitioned,
                partitions_total,
                partitions_done,
                automation_label(node),
                trigger["schedules"],
                trigger["sensors"],
            ]
        )

    # runs.json
    run_rows = [
        [
            r.dagster_run.run_id,
            r.dagster_run.job_name,
            r.dagster_run.status.value.lower(),
            iso(r.create_timestamp.timestamp()),
            iso(r.start_time),
            iso(r.end_time),
            round(r.end_time - r.start_time, 1) if r.start_time and r.end_time else None,
            r.dagster_run.tags.get("snapshot"),
        ]
        for r in runs
    ]

    # groups.json
    last_run = {}
    for row in run_rows:  # newest first
        last_run.setdefault(row[1], row)
    counts = {}
    for row in asset_rows:  # row[1]: the group
        counts[row[1]] = counts.get(row[1], 0) + 1
    group_rows = []
    for group in sorted(counts):
        job = group_jobs.get(group)
        run = last_run.get(job)
        group_rows.append(
            [group, titles.get(group, group.replace("_", " ").capitalize()), job, counts[group]]
            + ([run[0], run[2], run[4] or run[3], run[6]] if run else [None, None, None, None])
        )

    catalog_table, catalog_sql = catalog({r[0] for r in asset_rows})
    sql_rows += catalog_sql
    counts_by_type = {}
    for row in catalog_table["rows"]:
        counts_by_type[row[1]] = counts_by_type.get(row[1], 0) + 1

    meta = {
        "exported_at": iso(dt.datetime.now(dt.UTC).timestamp()),
        "dagster_version": dg.__version__,
        "with_instance": use_instance,
        "assets": len(asset_rows),
        "edges": sum(len(r[6]) for r in asset_rows),
        "groups": len(group_rows),
        "checks": len(check_rows),
        "runs": len(run_rows),
        "catalog": len(catalog_table["rows"]),
        "catalog_models": counts_by_type.get("model", 0),
        "catalog_sources": counts_by_type.get("source", 0),
        "catalog_tests": counts_by_type.get("test", 0),
        "catalog_macros": counts_by_type.get("macro", 0),
    }
    return {
        "assets": table(
            [
                "id",
                "group",
                "layer",
                "kinds",
                "description",
                "code",
                "upstream",
                "status",
                "materialized_at",
                "run_id",
                "row_count",
                "failed_at",
                "checks_passed",
                "checks_failed",
                "checks_total",
                "materializable",
                "latest_event",
                "latest_event_at",
                "partitioned",
                "partitions_total",
                "partitions_materialized",
                "automation_condition",
                "schedules",
                "sensors",
            ],
            asset_rows,
        ),
        "groups": table(
            ["group", "title", "job", "assets", "run_id", "run_status", "run_at", "run_seconds"], group_rows
        ),
        "sql": table(["id", "sql"], sql_rows),
        "catalog": catalog_table,
        "checks": table(["asset", "check", "status", "at", "run_id", "failed_rows"], check_rows),
        "runs": table(
            ["run_id", "job", "status", "created_at", "started_at", "ended_at", "seconds", "snapshot"], run_rows
        ),
        "meta": table(list(meta), [list(meta.values())]),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--no-instance", action="store_true", help="the graph only, without run history")
    args = parser.parse_args()
    if not args.no_instance and not os.getenv("DAGSTER_HOME"):
        raise SystemExit("DAGSTER_HOME is not set: run from dagster/ with direnv, or pass --no-instance")

    files = export(use_instance=not args.no_instance)
    if OUT.exists():
        for old in OUT.glob("*.json"):
            old.unlink()
    OUT.mkdir(parents=True, exist_ok=True)
    for name, data in files.items():
        (OUT / f"{name}.json").write_text(json.dumps(data, separators=(",", ":")))
    size = sum(p.stat().st_size for p in OUT.glob("*.json"))
    meta = dict(zip(files["meta"]["columns"], files["meta"]["rows"][0], strict=True))
    print(
        f"data-observability: {meta['assets']} assets, {meta['edges']} edges, {meta['checks']} checks, "
        f"{meta['runs']} runs, {meta['catalog']} catalog entries -> {OUT.relative_to(REPO)} ({size / 1e3:.0f} KB)"
    )


if __name__ == "__main__":
    main()
