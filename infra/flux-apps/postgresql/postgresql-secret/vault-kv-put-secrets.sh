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

echo "[INFO] PostgreSQL Secret Initialization"

# Function to check if a key exists in Vault
key_exists() {
  kubectl exec -n "$VAULT_NS" vault-0 -- \
    vault kv get -field="$1" secret/postgresql 2>/dev/null && return 0 || return 1
}

# Check if the secret path exists at all
SECRET_EXISTS=$(kubectl exec -n "$VAULT_NS" vault-0 -- \
  vault kv get secret/postgresql 2>/dev/null && echo "yes" || echo "no")

if [ "${SECRET_EXISTS}" = "no" ]; then
  echo "[INFO] Creating new PostgreSQL secret in Vault..."
  POSTGRES_PASSWORD=$(generate_password) || exit 1
  AIRFLOW_PASSWORD=$(generate_password) || exit 1
  DATA_WORKFLOWS_PASSWORD=$(generate_password) || exit 1
  kubectl exec -n "$VAULT_NS" vault-0 -- vault kv put secret/postgresql \
    postgres-username="postgres" \
    postgres-password="${POSTGRES_PASSWORD}" \
    airflow-username="airflow" \
    airflow-password="${AIRFLOW_PASSWORD}" \
    data-workflows-svc-username="data-workflows-svc" \
    data-workflows-svc-password="${DATA_WORKFLOWS_PASSWORD}"
  echo "[INFO] PostgreSQL secrets initialized successfully"
  exit 0
fi

echo "[INFO] Secret exists, checking for missing keys..."

# Check and add missing credentials using patch (preserves existing keys)
PATCH_ARGS=""

if ! key_exists "postgres-password"; then
  echo "[INFO] Adding postgres credentials..."
  PASS=$(generate_password) || exit 1
  PATCH_ARGS="${PATCH_ARGS} postgres-username=postgres postgres-password=${PASS}"
fi

if ! key_exists "airflow-password"; then
  echo "[INFO] Adding airflow credentials..."
  PASS=$(generate_password) || exit 1
  PATCH_ARGS="${PATCH_ARGS} airflow-username=airflow airflow-password=${PASS}"
fi

if ! key_exists "data-workflows-svc-password"; then
  echo "[INFO] Adding data-workflows-svc credentials..."
  PASS=$(generate_password) || exit 1
  PATCH_ARGS="${PATCH_ARGS} data-workflows-svc-username=data-workflows-svc data-workflows-svc-password=${PASS}"
fi

if [ -n "${PATCH_ARGS}" ]; then
  kubectl exec -n "$VAULT_NS" vault-0 -- vault kv patch secret/postgresql ${PATCH_ARGS}
  echo "[INFO] PostgreSQL secrets updated successfully"
else
  echo "[INFO] All PostgreSQL credentials already exist in Vault. Nothing to do."
fi
