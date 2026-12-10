#!/usr/bin/env bash
# One benchmark run on this machine, the same wherever it runs (GitHub Actions, Hugging Face Jobs, a laptop):
#
#   data-platforms/run.sh <platform> [scale]       # e.g. duckdb 0.1; after `uv sync --no-dev --group platforms`
#
# 1. records what the machine has (CPU, RAM, disk) before anything runs;
# 2. starts ClickHouse for the clickhouse platform (clickhouse/start.sh);
# 3. runs data_platforms_job for the platform and scale, sampling CPU, memory and disk every second;
# 4. prints what the run used of the machine (and adds it to the GitHub job summary when there is one),
#    and saves it next to the run's record: s3://<curated>/data-platforms/<platform>/tpch/sf<scale>/runs/<label>_usage.json
#
# Needs the repo's .env variables (DATALAB_S3_*, DAGSTER_*, DUCKLAKE_* for ducklake, SNOWFLAKE_* for
# snowflake) in the environment. PLATFORMS_COMPUTE names where it runs (github-actions, hf-jobs, laptop);
# PLATFORMS_RUN_LABEL labels the run (default: <compute>-<time>-<platform>). PLATFORMS_OUT keeps the files.
set -euo pipefail

PLATFORM=${1:?usage: run.sh <platform> [scale]}
SCALE=${2:-1}
REPO=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO"

export PLATFORMS_COMPUTE=${PLATFORMS_COMPUTE:-$([ -n "${GITHUB_ACTIONS:-}" ] && echo github-actions || echo laptop)}
export PLATFORMS_RUN_LABEL=${PLATFORMS_RUN_LABEL:-$PLATFORMS_COMPUTE-$(date -u +%Y%m%dT%H%M%SZ)-$PLATFORM}
export DAGSTER_HOME=${DAGSTER_HOME:-$REPO/dagster/dagster_home}
export AWS_CONFIG_FILE=${AWS_CONFIG_FILE:-$REPO/dagster/aws_config}
# Dagster's compute log manager reads only the AWS_* names (dagster/.envrc does the same).
export AWS_ACCESS_KEY_ID=${AWS_ACCESS_KEY_ID:-${DAGSTER_S3_ACCESS_KEY:-}}
export AWS_SECRET_ACCESS_KEY=${AWS_SECRET_ACCESS_KEY:-${DAGSTER_S3_SECRET_ACCESS_KEY:-}}
# ducklake_local's catalog: the same file for dbt's lake_local target and the Dagster step's measurements.
export PLATFORMS_LOCAL_CATALOG=${PLATFORMS_LOCAL_CATALOG:-${TMPDIR:-/tmp}/plat_ducklake_local.ducklake}
# duckdb_lake's DuckDB file while dbt builds it, before the Dagster step uploads it as the catalog.
export PLATFORMS_DUCKDB_LAKE_PATH=${PLATFORMS_DUCKDB_LAKE_PATH:-${TMPDIR:-/tmp}/plat_duckdb_lake.duckdb}
OUT=${PLATFORMS_OUT:-$(mktemp -d)}
mkdir -p "$OUT"
M=dagster/data_lab_dagster/machine.py

echo "== $PLATFORM, TPC-H sf$SCALE, $PLATFORMS_RUN_LABEL"
echo "== available"
python3 $M available "$REPO" | tee "$OUT/available.json"
{ nproc; free -h; df -h "$REPO" /tmp; } 2>/dev/null || true

if [ "$PLATFORM" = clickhouse ]; then
	export PLATFORMS_CLICKHOUSE_PASSWORD=${PLATFORMS_CLICKHOUSE_PASSWORD:-$(openssl rand -hex 16)}
	data-platforms/clickhouse/start.sh
	trap 'data-platforms/clickhouse/start.sh stop' EXIT
fi

(cd dbt && uv run --no-sync dbt parse --profiles-dir . --quiet)

python3 $M sample "$OUT/usage.csv" &
SAMPLER=$!
status=0
(cd dagster && uv run --no-sync dagster job execute -m data_lab_dagster.definitions -j data_platforms_job \
	--tags "{\"dagster/partition\": \"$PLATFORM\", \"scale\": \"$SCALE\"}") || status=$?
kill "$SAMPLER" 2>/dev/null || true
wait "$SAMPLER" 2>/dev/null || true

echo "== used"
python3 $M summary "$OUT/usage.csv" | tee "$OUT/usage.json"
{
	echo "### $PLATFORM, TPC-H sf$SCALE ($PLATFORMS_RUN_LABEL)"
	echo
	python3 $M markdown "$OUT/available.json" "$OUT/usage.csv"
	echo
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"

PLATFORM=$PLATFORM SCALE=$SCALE OUT=$OUT uv run --no-sync python - <<'EOF'
import json, os, sys

sys.path.insert(0, "dagster")
from data_lab_dagster.platforms import curated_bucket, prefix, s3_client

out = os.environ["OUT"]
body = {
    "label": os.environ["PLATFORMS_RUN_LABEL"],
    "available": json.load(open(f"{out}/available.json")),
    "used": json.load(open(f"{out}/usage.json")),
}
scale = f"{float(os.environ['SCALE']):g}"
key = f"{prefix(os.environ['PLATFORM'], scale)}/runs/{body['label']}_usage.json"
s3_client().put_object(Bucket=curated_bucket(), Key=key, Body=json.dumps(body, indent=2))
print(f"usage saved to s3://{curated_bucket()}/{key}")
EOF
exit $status
