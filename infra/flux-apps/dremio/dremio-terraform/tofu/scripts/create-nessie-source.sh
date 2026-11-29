#!/bin/sh
set -eu
. "$(dirname "$0")/http-helper.sh"

# Called by Tofu local-exec. Configuration is passed via environment variables:
#   DREMIO_URL, ADMIN_USERNAME, ADMIN_PASSWORD,
#   NESSIE_ENDPOINT, NESSIE_S3_KEY, NESSIE_S3_SECRET,
#   NESSIE_S3_ENDPOINT, NESSIE_S3_BUCKET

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
  \"name\": \"nessie\",
  \"type\": \"NESSIE\",
  \"config\": {
    \"nessieEndpoint\": \"$NESSIE_ENDPOINT\",
    \"nessieAuthType\": \"NONE\",
    \"credentialType\": \"ACCESS_KEY\",
    \"awsAccessKey\": \"$NESSIE_S3_KEY\",
    \"awsAccessSecret\": \"$NESSIE_S3_SECRET\",
    \"awsRootPath\": \"$NESSIE_S3_BUCKET\",
    \"secure\": true,
    \"propertyList\": [
      {\"name\": \"fs.s3a.path.style.access\", \"value\": \"true\"},
      {\"name\": \"fs.s3a.endpoint\", \"value\": \"${NESSIE_S3_ENDPOINT#https://}\"},
      {\"name\": \"fs.s3a.connection.ssl.enabled\", \"value\": \"true\"},
      {\"name\": \"fs.s3a.bucket.probe\", \"value\": \"0\"},
      {\"name\": \"dremio.s3.compat\", \"value\": \"true\"},
      {\"name\": \"dremio.s3.whitelisted.buckets\", \"value\": \"$NESSIE_S3_BUCKET\"}
    ]
  }
}"

echo "Creating Nessie source (PUT /apiv2/source/nessie) ..."

http_request PUT "$DREMIO_URL/apiv2/source/nessie" \
  "$PAYLOAD" \
  "Content-Type: application/json" \
  "Authorization: _dremio$TOKEN"

if [ "$HTTP_CODE" = "200" ]; then
  echo "Nessie source created/updated successfully."
else
  echo "ERROR: Nessie source creation returned HTTP $HTTP_CODE"
  echo "$HTTP_BODY" >&2
  exit 1
fi
