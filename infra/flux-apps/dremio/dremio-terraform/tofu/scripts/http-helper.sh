#!/bin/sh
# HTTP helper using nc (netcat) — POSIX sh compatible, no bash or curl needed.
# Provides http_request() for GET/POST/PUT with JSON payloads.
#
# Usage:
#   . ./scripts/http-helper.sh
#   http_request POST "http://host:9047/apiv2/login" '{"user":"x"}' "Content-Type: application/json"
#   echo "Status: $HTTP_CODE"
#   echo "Body: $HTTP_BODY"

# Globals set by http_request:
HTTP_CODE=""
HTTP_BODY=""

http_request() {
  _method="$1"; _url="$2"; _body="${3:-}"
  shift 3 2>/dev/null || shift $#
  # Remaining args are extra headers

  # Parse URL: http://host:port/path
  _rest="${_url#http://}"
  _hostport="${_rest%%/*}"
  _path="/${_rest#*/}"
  case "$_hostport" in
    *:*) _host="${_hostport%%:*}"; _port="${_hostport##*:}" ;;
    *)   _host="$_hostport"; _port=80 ;;
  esac

  _content_length=${#_body}

  # Build HTTP request in a temp file to avoid shell escaping issues
  _reqfile=$(mktemp)
  {
    printf "%s %s HTTP/1.1\r\n" "$_method" "$_path"
    printf "Host: %s\r\n" "$_host"
    printf "Connection: close\r\n"
    for _h in "$@"; do
      printf "%s\r\n" "$_h"
    done
    printf "Content-Length: %d\r\n" "$_content_length"
    printf "\r\n"
    printf "%s" "$_body"
  } > "$_reqfile"

  # Send via nc with retry for transient DNS failures
  _max_retries=5; _attempt=1; _response=""
  while [ "$_attempt" -le "$_max_retries" ]; do
    _response="$(nc -w 10 "$_host" "$_port" < "$_reqfile" 2>/dev/null)" && break
    echo "http_request: connection to $_host:$_port failed (attempt $_attempt/$_max_retries), retrying in 3s..." >&2
    sleep 3
    _attempt=$((_attempt + 1))
  done
  rm -f "$_reqfile"

  if [ -z "$_response" ]; then
    HTTP_CODE="000"
    HTTP_BODY="Connection refused after $_max_retries attempts: $_host:$_port"
    return 1
  fi

  # Parse status code from first line
  HTTP_CODE="$(echo "$_response" | head -1 | tr -d '\r' | awk '{print $2}')"

  # Extract body (everything after the first blank line)
  HTTP_BODY="$(echo "$_response" | sed '1,/^\r$/d')"

  return 0
}
