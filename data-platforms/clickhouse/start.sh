#!/usr/bin/env bash
# Starts a throwaway ClickHouse server for the benchmark's clickhouse platform (dbt --target clickhouse):
# nothing persists, as with DuckDB in memory. Defines the named collections hf_raw and hf_curated (the
# Hugging Face buckets, from DATALAB_S3_*), so the models read and write S3 without the keys appearing
# in their SQL. Listens on 127.0.0.1:8123 with the password PLATFORMS_CLICKHOUSE_PASSWORD, which dbt reads.
#
#   data-platforms/clickhouse/start.sh          # start (replacing a running one)
#   data-platforms/clickhouse/start.sh stop     # stop it and remove its data
#
# In Docker when Docker runs (GitHub Actions, a laptop), else as the single ClickHouse binary
# (Hugging Face Jobs, whose containers can't run Docker), downloaded into the state folder.
# PLATFORMS_CLICKHOUSE_MODE=docker|binary forces one; PLATFORMS_CLICKHOUSE_IMAGE picks the image.
# The version is printed once the server is up. data-platforms/run.sh calls this for you.
set -euo pipefail

NAME=platforms-clickhouse
IMAGE=${PLATFORMS_CLICKHOUSE_IMAGE:-clickhouse/clickhouse-server:latest}
STATE=${PLATFORMS_CLICKHOUSE_DIR:-${TMPDIR:-/tmp}/platforms-clickhouse}
MODE=${PLATFORMS_CLICKHOUSE_MODE:-$(docker info >/dev/null 2>&1 && echo docker || echo binary)}

stop() {
	docker rm -f "$NAME" >/dev/null 2>&1 || true
	if [ -f "$STATE/server.pid" ]; then
		kill "$(cat "$STATE/server.pid")" 2>/dev/null || true
		sleep 2
	fi
	rm -rf "$STATE/data" "$STATE/conf" "$STATE/server.pid"
}
stop
[ "${1:-}" = stop ] && exit 0

: "${DATALAB_S3_ENDPOINT:?set DATALAB_S3_* (from the .env file)}"
: "${DATALAB_S3_ACCESS_KEY:?}" "${DATALAB_S3_SECRET_ACCESS_KEY:?}"
: "${PLATFORMS_CLICKHOUSE_PASSWORD:?set the password dbt will use}"
RAW=${DATALAB_S3_RAW_BUCKET:-data-lab-raw}
CURATED=${DATALAB_S3_CURATED_BUCKET:-data-lab-curated}

mkdir -p "$STATE/conf" "$STATE/data"
chmod 700 "$STATE/conf"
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
} >"$STATE/conf/hf.xml"
# The default user (dbt's) may use the named collections: without it, s3(hf_raw, ...) is ACCESS_DENIED.
GRANT='<named_collection_control>1</named_collection_control><show_named_collections>1</show_named_collections>'
echo "<clickhouse><users><default>$GRANT</default></users></clickhouse>" >"$STATE/conf/hf-user.xml"

if [ "$MODE" = docker ]; then
	chmod 755 "$STATE/conf"
	chmod 644 "$STATE/conf/hf.xml" "$STATE/conf/hf-user.xml" # read by the server's own user in the container
	docker run -d --name "$NAME" \
		-p 127.0.0.1:8123:8123 \
		-e CLICKHOUSE_PASSWORD="$PLATFORMS_CLICKHOUSE_PASSWORD" \
		-v "$STATE/conf/hf.xml:/etc/clickhouse-server/config.d/hf.xml:ro" \
		-v "$STATE/conf/hf-user.xml:/etc/clickhouse-server/users.d/hf-user.xml:ro" \
		--ulimit nofile=262144:262144 \
		"$IMAGE" >/dev/null
	logs() { docker logs "$NAME" 2>&1 | tail -20; }
else
	if [ ! -x "$STATE/clickhouse" ]; then
		echo "downloading the ClickHouse binary to $STATE" >&2
		(cd "$STATE" && curl -fsSL https://clickhouse.com/ | sh >/dev/null)
	fi
	D=$STATE/data
	cat >"$STATE/conf/config.xml" <<EOF
<clickhouse>
	<logger><level>warning</level><log>$D/server.log</log><errorlog>$D/error.log</errorlog></logger>
	<listen_host>127.0.0.1</listen_host>
	<http_port>8123</http_port>
	<tcp_port>9000</tcp_port>
	<path>$D/</path>
	<tmp_path>$D/tmp/</tmp_path>
	<user_files_path>$D/user_files/</user_files_path>
	<format_schema_path>$D/format_schemas/</format_schema_path>
	<users_config>users.xml</users_config>
	<mark_cache_size>1073741824</mark_cache_size>
</clickhouse>
EOF
	cat >"$STATE/conf/users.xml" <<EOF
<clickhouse>
	<profiles><default/></profiles>
	<quotas><default/></quotas>
	<users>
		<default>
			<password>$PLATFORMS_CLICKHOUSE_PASSWORD</password>
			<networks><ip>127.0.0.1</ip><ip>::1</ip></networks>
			<profile>default</profile>
			<quota>default</quota>
			$GRANT
		</default>
	</users>
</clickhouse>
EOF
	mkdir -p "$STATE/conf/config.d"
	mv "$STATE/conf/hf.xml" "$STATE/conf/config.d/hf.xml"
	nohup "$STATE/clickhouse" server --config-file="$STATE/conf/config.xml" >"$STATE/stdout.log" 2>&1 &
	echo $! >"$STATE/server.pid"
	logs() { tail -20 "$STATE/stdout.log" "$D/error.log" 2>/dev/null; }
fi

for _ in $(seq 90); do
	if version=$(curl -fsS -u "default:$PLATFORMS_CLICKHOUSE_PASSWORD" "http://127.0.0.1:8123/?query=select%20version()" 2>/dev/null); then
		echo "ClickHouse $version up ($MODE$([ "$MODE" = docker ] && echo ", $IMAGE"))"
		exit 0
	fi
	sleep 1
done
logs >&2
echo "ClickHouse did not start" >&2
exit 1
