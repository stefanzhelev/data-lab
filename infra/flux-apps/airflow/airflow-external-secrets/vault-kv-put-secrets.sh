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

echo "[INFO] Airflow Secret Initialization"

# Generate Fernet key using local openssl (32 random bytes, base64 encoded)
generate_fernet_key() {
  openssl rand -base64 32
}

# Function to get a field from Vault (returns empty string if not found)
get_vault_field() {
  local field=$1
  kubectl exec -n "$VAULT_NS" vault-0 -- \
    vault kv get -field="${field}" secret/airflow 2>/dev/null || echo ""
}

# Validate required environment variables for Git sync
if [ -z "${GIT_SYNC_TOKEN}" ]; then
    echo "[ERROR] GIT_SYNC_TOKEN environment variable is not set"
    exit 1
fi

if [ -z "${GIT_SYNC_USERNAME}" ]; then
    echo "[ERROR] GIT_SYNC_USERNAME environment variable is not set"
    exit 1
fi

if [ -z "${GIT_SYNC_REPO}" ]; then
    echo "[ERROR] GIT_SYNC_REPO environment variable is not set"
    exit 1
fi

echo "[INFO] Git credentials validated: username=${GIT_SYNC_USERNAME}, repo=${GIT_SYNC_REPO}"

# Check each field individually
EXISTING_REDIS_PASSWORD=$(get_vault_field "redis-password")
EXISTING_FERNET_KEY=$(get_vault_field "fernet-key")
EXISTING_API_SECRET_KEY=$(get_vault_field "api-secret-key")
EXISTING_JWT_SECRET=$(get_vault_field "jwt-secret")
EXISTING_GIT_USERNAME=$(get_vault_field "git-username")
EXISTING_GIT_TOKEN=$(get_vault_field "git-token")
EXISTING_GIT_REPO=$(get_vault_field "git-repo")
EXISTING_ADMIN_USERNAME=$(get_vault_field "admin-username")
EXISTING_ADMIN_PASSWORD=$(get_vault_field "admin-password")

# Build the vault kv patch command arguments
VAULT_ARGS=""
NEEDS_UPDATE=false

# Check redis-password
if [ -z "${EXISTING_REDIS_PASSWORD}" ]; then
    echo "[INFO] redis-password is missing, generating..."
    REDIS_PASSWORD=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} redis-password=${REDIS_PASSWORD}"
    NEEDS_UPDATE=true
else
    echo "[INFO] redis-password already exists, skipping"
fi

# Check fernet-key
if [ -z "${EXISTING_FERNET_KEY}" ]; then
    echo "[INFO] fernet-key is missing, generating..."
    FERNET_KEY=$(generate_fernet_key) || exit 1
    VAULT_ARGS="${VAULT_ARGS} fernet-key=${FERNET_KEY}"
    NEEDS_UPDATE=true
else
    echo "[INFO] fernet-key already exists, skipping"
fi

# Check api-secret-key (Airflow 3.x API authentication)
if [ -z "${EXISTING_API_SECRET_KEY}" ]; then
    echo "[INFO] api-secret-key is missing, generating..."
    API_SECRET_KEY=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} api-secret-key=${API_SECRET_KEY}"
    NEEDS_UPDATE=true
else
    echo "[INFO] api-secret-key already exists, skipping"
fi

# Check jwt-secret (Airflow 3.x JWT authentication)
if [ -z "${EXISTING_JWT_SECRET}" ]; then
    echo "[INFO] jwt-secret is missing, generating..."
    JWT_SECRET=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} jwt-secret=${JWT_SECRET}"
    NEEDS_UPDATE=true
else
    echo "[INFO] jwt-secret already exists, skipping"
fi

# Check git credentials
if [ -z "${EXISTING_GIT_USERNAME}" ]; then
    VAULT_ARGS="${VAULT_ARGS} git-username=${GIT_SYNC_USERNAME}"
    NEEDS_UPDATE=true
else
    echo "[INFO] git-username already exists, skipping"
fi

if [ -z "${EXISTING_GIT_TOKEN}" ]; then
    VAULT_ARGS="${VAULT_ARGS} git-token=${GIT_SYNC_TOKEN}"
    NEEDS_UPDATE=true
else
    echo "[INFO] git-token already exists, skipping"
fi

if [ -z "${EXISTING_GIT_REPO}" ]; then
    VAULT_ARGS="${VAULT_ARGS} git-repo=${GIT_SYNC_REPO}"
    NEEDS_UPDATE=true
else
    echo "[INFO] git-repo already exists, skipping"
fi

# Check admin-username
if [ -z "${EXISTING_ADMIN_USERNAME}" ]; then
    echo "[INFO] admin-username is missing, setting to 'admin'..."
    VAULT_ARGS="${VAULT_ARGS} admin-username=admin"
    NEEDS_UPDATE=true
else
    echo "[INFO] admin-username already exists, skipping"
fi

# Check admin-password
if [ -z "${EXISTING_ADMIN_PASSWORD}" ]; then
    echo "[INFO] admin-password is missing, generating..."
    ADMIN_PASSWORD=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} admin-password=${ADMIN_PASSWORD}"
    NEEDS_UPDATE=true
    echo "[INFO] Generated admin password: ${ADMIN_PASSWORD}"
else
    echo "[INFO] admin-password already exists, skipping"
fi

# Apply updates if any fields need updating
if [ "${NEEDS_UPDATE}" = true ]; then
    echo "[INFO] Updating Vault secrets..."
    # Check if secret exists (any field found means it exists)
    if [ -n "${EXISTING_REDIS_PASSWORD}${EXISTING_FERNET_KEY}${EXISTING_API_SECRET_KEY}${EXISTING_JWT_SECRET}${EXISTING_GIT_USERNAME}${EXISTING_GIT_TOKEN}${EXISTING_GIT_REPO}${EXISTING_ADMIN_USERNAME}${EXISTING_ADMIN_PASSWORD}" ]; then
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv patch secret/airflow ${VAULT_ARGS}
    else
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv put secret/airflow ${VAULT_ARGS}
    fi
    echo "[INFO] Airflow secrets updated successfully"
else
    echo "[INFO] All Airflow secrets already exist. Nothing to update."
fi
