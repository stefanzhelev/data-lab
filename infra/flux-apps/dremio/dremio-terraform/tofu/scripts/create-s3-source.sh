#!/bin/sh
set -eu
. "$(dirname "$0")/http-helper.sh"

# Called by Tofu local-exec. Configuration is passed via environment variables:
#   DREMIO_URL, ADMIN_USERNAME, ADMIN_PASSWORD,
#   S3_SOURCE_KEY, S3_SOURCE_SECRET, S3_SOURCE_ENDPOINT, S3_SOURCE_BUCKET

echo "Logging into Dremio at $DREMIO_URL ..."

# Login as admin to get token
http_request POST "$DREMIO_URL/apiv2/login" \
  "{\"userName\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}" \
  "Content-Type: application/json"

TOKEN=$(echo "$HTTP_BODY" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
  echo "ERROR: Failed to get auth token from Dremio"
  echo "Response: $HTTP_BODY" >&2
  exit 1
fi
echo "Login successful."

# Build the source payload
PAYLOAD="{
  \"name\": \"$S3_SOURCE_BUCKET\",
  \"type\": \"S3\",
  \"config\": {
    \"credentialType\": \"ACCESS_KEY\",
    \"accessKey\": \"$S3_SOURCE_KEY\",
    \"accessSecret\": \"$S3_SOURCE_SECRET\",
    \"secure\": true,
    \"rootPath\": \"/\",
    \"compatibilityMode\": true,
    \"defaultCtasFormat\": \"ICEBERG\",
    \"whitelistedBuckets\": [\"$S3_SOURCE_BUCKET\"],
    \"propertyList\": [
      {\"name\": \"fs.s3a.path.style.access\", \"value\": \"true\"},
      {\"name\": \"fs.s3a.endpoint\", \"value\": \"$S3_SOURCE_ENDPOINT\"},
      {\"name\": \"fs.s3a.connection.ssl.enabled\", \"value\": \"true\"},
      {\"name\": \"dremio.s3.compat\", \"value\": \"true\"}
    ]
  }
}"

echo "Creating S3 source '$S3_SOURCE_BUCKET' (PUT /apiv2/source/$S3_SOURCE_BUCKET) ..."

http_request PUT "$DREMIO_URL/apiv2/source/$S3_SOURCE_BUCKET" \
  "$PAYLOAD" \
  "Content-Type: application/json" \
  "Authorization: _dremio$TOKEN"

if [ "$HTTP_CODE" = "200" ]; then
  echo "S3 source '$S3_SOURCE_BUCKET' created/updated successfully."
else
  echo "ERROR: S3 source creation returned HTTP $HTTP_CODE"
  echo "$HTTP_BODY" >&2
  exit 1
fi
