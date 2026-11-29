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

echo "[INFO] Nessie Secret Initialization"

# Function to get a field from Vault (returns empty string if not found)
get_vault_field() {
  local field=$1
  kubectl exec -n "$VAULT_NS" vault-0 -- \
    vault kv get -field="${field}" secret/nessie 2>/dev/null || echo ""
}

# Check each field individually
EXISTING_USERNAME=$(get_vault_field "nessie-username")
EXISTING_PASSWORD=$(get_vault_field "nessie-password")
EXISTING_S3_ACCESS=$(get_vault_field "s3-access-key")
EXISTING_S3_SECRET=$(get_vault_field "s3-secret-key")

# Build the vault kv command arguments
VAULT_ARGS=""
NEEDS_UPDATE=false

# Check nessie PostgreSQL credentials
if [ -z "${EXISTING_USERNAME}" ]; then
    echo "[INFO] nessie-username is missing, setting..."
    VAULT_ARGS="${VAULT_ARGS} nessie-username=nessie"
    NEEDS_UPDATE=true
else
    echo "[INFO] nessie-username already exists, skipping"
fi

if [ -z "${EXISTING_PASSWORD}" ]; then
    echo "[INFO] nessie-password is missing, generating..."
    NESSIE_PASSWORD=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} nessie-password=${NESSIE_PASSWORD}"
    NEEDS_UPDATE=true
else
    echo "[INFO] nessie-password already exists, skipping"
fi

# Check S3/MinIO credentials for Nessie warehouse
if [ -z "${EXISTING_S3_ACCESS}" ]; then
    echo "[INFO] s3-access-key is missing, setting..."
    VAULT_ARGS="${VAULT_ARGS} s3-access-key=nessie-s3"
    NEEDS_UPDATE=true
else
    echo "[INFO] s3-access-key already exists, skipping"
fi

if [ -z "${EXISTING_S3_SECRET}" ]; then
    echo "[INFO] s3-secret-key is missing, generating..."
    S3_SECRET=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} s3-secret-key=${S3_SECRET}"
    NEEDS_UPDATE=true
else
    echo "[INFO] s3-secret-key already exists, skipping"
fi

# Apply updates if any fields need updating
if [ "${NEEDS_UPDATE}" = true ]; then
    echo "[INFO] Updating Vault secrets..."
    # Check if secret exists (any field found means it exists)
    if [ -n "${EXISTING_USERNAME}${EXISTING_PASSWORD}${EXISTING_S3_ACCESS}${EXISTING_S3_SECRET}" ]; then
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv patch secret/nessie ${VAULT_ARGS}
    else
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv put secret/nessie ${VAULT_ARGS}
    fi
    echo "[INFO] Nessie secrets updated successfully"
else
    echo "[INFO] All Nessie secrets already exist. Nothing to update."
fi
