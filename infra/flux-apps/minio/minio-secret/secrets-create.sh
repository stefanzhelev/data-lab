#!/bin/bash
set -e

echo "[INFO] MinIO Secret Initialization"

# Check if secret already exists
EXISTING_USER=$(kubectl exec -n vault vault-0 -- \
  vault kv get -field=root-user secret/minio 2>/dev/null || echo "")

if [ -n "${EXISTING_USER}" ]; then
    echo "[INFO] MinIO credentials already exist in Vault. Skipping."
    exit 0
fi

echo "[INFO] Generating and storing MinIO credentials in Vault..."
kubectl exec -n vault vault-0 -- vault kv put secret/minio \
  root-user="admin" \
  root-password="$(openssl rand -base64 48 | tr -d '=+/' | cut -c1-32)"

echo "[INFO] ✅ MinIO secrets initialized successfully"
