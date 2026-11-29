#!/bin/sh
set -eu
. "$(dirname "$0")/http-helper.sh"

# Called by Tofu local-exec. Credentials are passed via environment variables:
#   DREMIO_URL, ADMIN_USERNAME, ADMIN_PASSWORD

http_request PUT "$DREMIO_URL/apiv2/bootstrap/firstuser" \
  "{\"userName\": \"$ADMIN_USERNAME\", \"firstName\": \"Admin\", \"lastName\": \"User\", \"email\": \"admin@dremio.local\", \"password\": \"$ADMIN_PASSWORD\"}" \
  "Content-Type: application/json" \
  "Authorization: _dremionull"

if [ "$HTTP_CODE" = "200" ]; then
  echo "First admin user bootstrapped successfully."
else
  echo "First user already exists (HTTP $HTTP_CODE). Skipping bootstrap."
fi
