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
MINIO_NS="${MINIO_NS:-${NS_PREFIX}minio${NS_SUFFIX}}"

echo "[INFO] MinIO Secret Initialization"

# Function to get a field from Vault (returns empty string if not found)
get_vault_field() {
  local field=$1
  kubectl exec -n "$VAULT_NS" vault-0 -- \
    vault kv get -field="${field}" secret/minio 2>/dev/null || echo ""
}

# Check each field individually
EXISTING_ROOT_USER=$(get_vault_field "root-user")
EXISTING_ROOT_PASSWORD=$(get_vault_field "root-password")
EXISTING_AIRFLOW_LOGS_USER=$(get_vault_field "airflow-logs-user")
EXISTING_AIRFLOW_LOGS_PASSWORD=$(get_vault_field "airflow-logs-password")

# Build the vault kv patch command arguments
VAULT_ARGS=""
NEEDS_UPDATE=false

# Check root credentials
if [ -z "${EXISTING_ROOT_USER}" ]; then
    echo "[INFO] root-user is missing, setting..."
    VAULT_ARGS="${VAULT_ARGS} root-user=admin"
    NEEDS_UPDATE=true
else
    echo "[INFO] root-user already exists, skipping"
fi

if [ -z "${EXISTING_ROOT_PASSWORD}" ]; then
    echo "[INFO] root-password is missing, generating..."
    ROOT_PASSWORD=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} root-password=${ROOT_PASSWORD}"
    NEEDS_UPDATE=true
else
    echo "[INFO] root-password already exists, skipping"
fi

# Check airflow-logs credentials (for Airflow remote logging to MinIO)
if [ -z "${EXISTING_AIRFLOW_LOGS_USER}" ]; then
    echo "[INFO] airflow-logs-user is missing, setting..."
    VAULT_ARGS="${VAULT_ARGS} airflow-logs-user=airflow-logs"
    NEEDS_UPDATE=true
else
    echo "[INFO] airflow-logs-user already exists, skipping"
fi

if [ -z "${EXISTING_AIRFLOW_LOGS_PASSWORD}" ]; then
    echo "[INFO] airflow-logs-password is missing, generating..."
    AIRFLOW_LOGS_PASSWORD=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} airflow-logs-password=${AIRFLOW_LOGS_PASSWORD}"
    NEEDS_UPDATE=true
else
    echo "[INFO] airflow-logs-password already exists, skipping"
fi

# Check airflow-logs-endpoint (URL-encoded endpoint for Airflow connection URI)
EXISTING_AIRFLOW_LOGS_ENDPOINT=$(get_vault_field "airflow-logs-endpoint")
if [ -z "${EXISTING_AIRFLOW_LOGS_ENDPOINT}" ]; then
    echo "[INFO] airflow-logs-endpoint is missing, setting..."
    # URL-encoded: http://minio.{MINIO_NS}.svc.cluster.local:9003
    # %3A = :, %2F = /
    VAULT_ARGS="${VAULT_ARGS} airflow-logs-endpoint=http%3A%2F%2Fminio.${MINIO_NS}.svc.cluster.local%3A9003"
    NEEDS_UPDATE=true
else
    echo "[INFO] airflow-logs-endpoint already exists, skipping"
fi

# Check DLT credentials (for DLT data pipeline access to MinIO)
EXISTING_DLT_USER=$(get_vault_field "dlt-user")
EXISTING_DLT_PASSWORD=$(get_vault_field "dlt-password")

if [ -z "${EXISTING_DLT_USER}" ]; then
    echo "[INFO] dlt-user is missing, setting..."
    VAULT_ARGS="${VAULT_ARGS} dlt-user=dlt"
    NEEDS_UPDATE=true
else
    echo "[INFO] dlt-user already exists, skipping"
fi

if [ -z "${EXISTING_DLT_PASSWORD}" ]; then
    echo "[INFO] dlt-password is missing, generating..."
    DLT_PASSWORD=$(generate_password) || exit 1
    VAULT_ARGS="${VAULT_ARGS} dlt-password=${DLT_PASSWORD}"
    NEEDS_UPDATE=true
else
    echo "[INFO] dlt-password already exists, skipping"
fi

# Apply updates if any fields need updating
if [ "${NEEDS_UPDATE}" = true ]; then
    echo "[INFO] Updating Vault secrets..."
    # Check if secret exists (any field found means it exists)
    if [ -n "${EXISTING_ROOT_USER}${EXISTING_ROOT_PASSWORD}${EXISTING_AIRFLOW_LOGS_USER}${EXISTING_AIRFLOW_LOGS_PASSWORD}${EXISTING_AIRFLOW_LOGS_ENDPOINT}${EXISTING_DLT_USER}${EXISTING_DLT_PASSWORD}" ]; then
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv patch secret/minio ${VAULT_ARGS}
    else
        kubectl exec -n "$VAULT_NS" vault-0 -- vault kv put secret/minio ${VAULT_ARGS}
    fi
    echo "[INFO] MinIO secrets updated successfully"
else
    echo "[INFO] All MinIO secrets already exist. Nothing to update."
fi
