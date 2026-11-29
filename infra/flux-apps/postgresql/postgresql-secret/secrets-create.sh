#!/bin/bash
set -e

echo "[INFO] PostgreSQL Secret Initialization"

# Check if secret already exists
EXISTING_PASSWORD=$(kubectl exec -n vault vault-0 -- \
  vault kv get -field=postgres-password secret/postgresql 2>/dev/null || echo "")

if [ -n "${EXISTING_PASSWORD}" ]; then
    echo "[INFO] PostgreSQL passwords already exist in Vault. Skipping."
    exit 0
fi

echo "[INFO] Generating and storing PostgreSQL credentials in Vault..."
kubectl exec -n vault vault-0 -- vault kv put secret/postgresql \
  postgres-username="postgres" \
  postgres-password="$(openssl rand -base64 48 | tr -d '=+/' | cut -c1-32)" \
  airflow-username="airflow" \
  airflow-password="$(openssl rand -base64 48 | tr -d '=+/' | cut -c1-32)"

echo "[INFO] ✅ PostgreSQL secrets initialized successfully"
