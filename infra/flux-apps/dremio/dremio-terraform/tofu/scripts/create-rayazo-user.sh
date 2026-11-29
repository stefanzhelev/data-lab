#!/bin/sh
set -eu
. "$(dirname "$0")/http-helper.sh"

# Called by Tofu local-exec. Credentials are passed via environment variables:
#   DREMIO_URL, ADMIN_USERNAME, ADMIN_PASSWORD, RAYAZO_USERNAME, RAYAZO_PASSWORD

# Login as admin to get token
http_request POST "$DREMIO_URL/apiv2/login" \
  "{\"userName\": \"$ADMIN_USERNAME\", \"password\": \"$ADMIN_PASSWORD\"}" \
  "Content-Type: application/json"

TOKEN=$(echo "$HTTP_BODY" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)

if [ -z "$TOKEN" ]; then
  echo "ERROR: Failed to get auth token from Dremio"
  exit 1
fi

# Create/update rayazo user (PUT is idempotent)
http_request PUT "$DREMIO_URL/apiv2/user/$RAYAZO_USERNAME" \
  "{\"userName\": \"$RAYAZO_USERNAME\", \"firstName\": \"Rayazo\", \"lastName\": \"User\", \"email\": \"rayazo@dremio.local\", \"password\": \"$RAYAZO_PASSWORD\"}" \
  "Content-Type: application/json" \
  "Authorization: _dremio$TOKEN"

if [ "$HTTP_CODE" = "200" ]; then
  echo "User '$RAYAZO_USERNAME' created/updated successfully."
else
  echo "ERROR: User creation returned HTTP $HTTP_CODE"
  exit 1
fi
