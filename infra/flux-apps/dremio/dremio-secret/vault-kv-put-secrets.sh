#!/bin/bash
set -e

# Parse arguments or use environment variables from parent script
while [[ $# -gt 0 ]]; do
  case $1 in
    --ns-prefix) NS_PREFIX="$2"; shift 2 ;;
    --ns-suffix) NS_SUFFIX="$2"; shift 2 ;;
    *) shift ;;
  esac
done

# Set defaults (supports both direct invocation and environment variable inheritance)
NS_PREFIX="${NS_PREFIX:-}"
NS_SUFFIX="${NS_SUFFIX:-}"
VAULT_NS="${VAULT_NS:-${NS_PREFIX}vault${NS_SUFFIX}}"

echo "[INFO] Dremio Secret Initialization"

# Function to get a field from Vault (returns empty string if not found)
get_vault_field() {
  local field=$1
  kubectl exec -n "$VAULT_NS" vault-0 -- \
    vault kv get -field="${field}" secret/dremio 2>/dev/null || echo ""
}

# Check each field individually
EXISTING_ACCESS_KEY=$(get_vault_field "access-key")
EXISTING_SECRET_KEY=$(get_vault_field "secret-key")

# Build the vault kv command arguments
VAULT_ARGS=""
NEEDS_UPDATE=false

# Check dremio S3 credentials
if [ -z "${EXISTING_ACCESS_KEY}" ]; then
    echo "[INFO] access-key is missing, setting..."
    VAULT_ARGS="${VAULT_ARGS} access-key=dremio"
    NEEDS_UPDATE=true
else
    echo "[INFO] access-key already exists, skipping"
fi

if [ -z "${EXISTING_SECRET_KEY}" ]; then
    echo "[INFO] secret-key is missing, generating..."
    SECRET_KEY=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} secret-key=${SECRET_KEY}"
    NEEDS_UPDATE=true
else
    echo "[INFO] secret-key already exists, skipping"
fi

# Apply updates if any fields need updating
if [ "${NEEDS_UPDATE}" = true ]; then
    echo "[INFO] Updating Vault secrets..."
    # Check if secret exists (any field found means it exists)
    if [ -n "${EXISTING_ACCESS_KEY}${EXISTING_SECRET_KEY}" ]; then
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv patch secret/dremio ${VAULT_ARGS}
    else
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv put secret/dremio ${VAULT_ARGS}
    fi
    echo "[INFO] Dremio secrets updated successfully"
else
    echo "[INFO] All Dremio secrets already exist. Nothing to update."
fi
