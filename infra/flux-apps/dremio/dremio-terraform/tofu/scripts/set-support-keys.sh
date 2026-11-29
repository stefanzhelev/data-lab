#!/bin/sh
set -eu
. "$(dirname "$0")/http-helper.sh"

# Called by Tofu local-exec. Variables passed via environment:
#   DREMIO_URL, ADMIN_USERNAME, ADMIN_PASSWORD, SUPPORT_KEY, SUPPORT_VALUE

# Login as admin to get token
http_request POST "$DREMIO_URL/apiv2/login" \
  "{\"userName\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}" \
  "Content-Type: application/json"

TOKEN=$(echo "$HTTP_BODY" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
  echo "ERROR: Failed to get auth token from Dremio"
  exit 1
fi

# GET the current setting to discover its type
http_request GET "$DREMIO_URL/apiv2/settings/$SUPPORT_KEY" \
  "" \
  "Content-Type: application/json" \
  "Authorization: _dremio$TOKEN"

SETTING_TYPE=$(echo "$HTTP_BODY" | grep -o '"type":"[^"]*"' | cut -d'"' -f4)

http_request PUT "$DREMIO_URL/apiv2/settings/$SUPPORT_KEY" \
  "{\"type\": \"$SETTING_TYPE\", \"id\": \"$SUPPORT_KEY\", \"value\": $SUPPORT_VALUE}" \
  "Content-Type: application/json" \
  "Authorization: _dremio$TOKEN"

if [ "$HTTP_CODE" = "200" ]; then
  echo "Support key '$SUPPORT_KEY' set to $SUPPORT_VALUE."
else
  echo "ERROR: Setting support key '$SUPPORT_KEY' returned HTTP $HTTP_CODE: $HTTP_BODY"
  exit 1
fi
