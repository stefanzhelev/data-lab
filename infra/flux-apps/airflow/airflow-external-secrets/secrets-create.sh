#!/bin/bash
set -e

echo "[INFO] Airflow/Redis Secret Initialization"

# Check if secret already exists
EXISTING_PASSWORD=$(kubectl exec -n vault vault-0 -- \
  vault kv get -field=redis-password secret/airflow 2>/dev/null || echo "")

if [ -n "${EXISTING_PASSWORD}" ]; then
    echo "[INFO] Redis password already exists in Vault. Skipping."
    exit 0
fi

echo "[INFO] Generating and storing Redis credentials in Vault..."
kubectl exec -n vault vault-0 -- vault kv put secret/airflow \
  redis-password="$(openssl rand -base64 48 | tr -d '=+/' | cut -c1-32)"

echo "[INFO] ✅ Airflow/Redis secrets initialized successfully"
