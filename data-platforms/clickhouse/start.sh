#!/usr/bin/env bash
# Starts a throwaway ClickHouse server in Docker for the benchmark's clickhouse platform (dbt --target
# clickhouse): nothing persists, as with DuckDB in memory. Defines the named collections hf_raw and
# hf_curated (the Hugging Face buckets, from DATALAB_S3_*), so the models read and write S3 without the
# keys appearing in their SQL. Exports nothing: dbt reads PLATFORMS_CLICKHOUSE_PASSWORD, which this sets
# up if it is unset (printing it in GitHub Actions' env file when there is one).
#
#   data-platforms/clickhouse/start.sh          # start (replacing a running one)
#   data-platforms/clickhouse/start.sh stop     # stop and remove it
#
# PLATFORMS_CLICKHOUSE_IMAGE picks the image (default below); the version is printed once it is up.
set -euo pipefail

NAME=platforms-clickhouse
IMAGE=${PLATFORMS_CLICKHOUSE_IMAGE:-clickhouse/clickhouse-server:latest}

docker rm -f "$NAME" >/dev/null 2>&1 || true
[ "${1:-}" = stop ] && exit 0

: "${DATALAB_S3_ENDPOINT:?set DATALAB_S3_* (the repo's .env)}"
: "${DATALAB_S3_ACCESS_KEY:?}" "${DATALAB_S3_SECRET_ACCESS_KEY:?}"
RAW=${DATALAB_S3_RAW_BUCKET:-data-lab-raw}
CURATED=${DATALAB_S3_CURATED_BUCKET:-data-lab-curated}

if [ -z "${PLATFORMS_CLICKHOUSE_PASSWORD:-}" ]; then
	PLATFORMS_CLICKHOUSE_PASSWORD=$(openssl rand -hex 16)
	if [ -n "${GITHUB_ENV:-}" ]; then
		echo "::add-mask::$PLATFORMS_CLICKHOUSE_PASSWORD"
		echo "PLATFORMS_CLICKHOUSE_PASSWORD=$PLATFORMS_CLICKHOUSE_PASSWORD" >>"$GITHUB_ENV"
	else
		echo "export PLATFORMS_CLICKHOUSE_PASSWORD=$PLATFORMS_CLICKHOUSE_PASSWORD   # for dbt" >&2
	fi
fi

CONF=$(mktemp -d)
chmod 700 "$CONF"
collection() { # name bucket
	cat <<EOF
		<$1>
			<url>${DATALAB_S3_ENDPOINT%/}/$2/</url>
			<access_key_id>$DATALAB_S3_ACCESS_KEY</access_key_id>
			<secret_access_key>$DATALAB_S3_SECRET_ACCESS_KEY</secret_access_key>
		</$1>
EOF
}
{
	echo "<clickhouse>"
	echo "	<named_collections>"
	collection hf_raw "$RAW"
	collection hf_curated "$CURATED"
	echo "	</named_collections>"
	echo "</clickhouse>"
} >"$CONF/hf.xml"
chmod 644 "$CONF/hf.xml" # read by the server's own user inside the container

docker run -d --name "$NAME" \
	-p 127.0.0.1:8123:8123 \
	-e CLICKHOUSE_PASSWORD="$PLATFORMS_CLICKHOUSE_PASSWORD" \
	-v "$CONF/hf.xml:/etc/clickhouse-server/config.d/hf.xml:ro" \
	--ulimit nofile=262144:262144 \
	"$IMAGE" >/dev/null

for _ in $(seq 60); do
	if version=$(curl -fsS -u "default:$PLATFORMS_CLICKHOUSE_PASSWORD" "http://127.0.0.1:8123/?query=select%20version()" 2>/dev/null); then
		echo "ClickHouse $version up ($IMAGE)"
		exit 0
	fi
	sleep 1
done
docker logs "$NAME" | tail -20 >&2
echo "ClickHouse did not start" >&2
exit 1
