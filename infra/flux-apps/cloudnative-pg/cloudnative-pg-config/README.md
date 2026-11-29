# PostgreSQL Access

## Port Forwarding

```bash
# If port 5432 is available
kubectl port-forward -n postgresql2 svc/postgresql2-rw 5432:5432

# If port 5432 is in use, use an alternative port
kubectl port-forward -n postgresql2 svc/postgresql2-rw 5433:5432
```

## Credentials

**Username:** `postgres`
**Password:** Get with:
```bash
kubectl get secret -n postgresql2 postgresql2-app -o jsonpath='{.data.password}' | base64 --decode
```

## Connection URLs

**Local (via port forward on 5432):**
```
postgresql://postgres:<password>@localhost:5432/postgres
```

**Local (via port forward on 5433):**
```
postgresql://postgres:<password>@localhost:5433/postgres
```

**In-cluster:**
```
postgresql://postgres:<password>@postgresql2-rw.postgresql2.svc.cluster.local:5432/postgres
```

## Available Databases

- `postgres` (default)
- `airflow`

## Available Schemas

- `public`
- `raw`
- `raw2`
- `raw3`
- `sources`

## Password Sync Status

All PostgreSQL2 passwords have been consolidated across:
- `postgresql2-app` secret (in postgresql2 namespace)
- `postgresql2-superuser` secret (in postgresql2 namespace)
- `airflow-metadata-secret` (in airflow-v5 namespace)

To verify password sync status:
```bash
# Check postgresql2 secrets
kubectl get secret -n postgresql2 postgresql2-app -o jsonpath='{.data.password}' | base64 --decode
kubectl get secret -n postgresql2 postgresql2-superuser -o jsonpath='{.data.password}' | base64 --decode

# Check airflow-v5 connection
kubectl get secret -n airflow-v5 airflow-metadata-secret -o jsonpath='{.data.connection}' | base64 --decode
```

## Vault Integration

### Fully Automated Password Management

Both PostgreSQL users are managed via Vault with auto-generated passwords:

**Flow:**
1. Password Generators (ESO) → create random 32-char passwords
2. PushSecret (ESO) → pushes to Vault at `secret/configs/postgresql`
3. PushSecret → creates K8s secret `postgresql-credentials`

**Users:**
- `postgres` (superuser) - password from `postgres-password` generator
- `airflow` (app user) - password from `airflow-password` generator

**Features:**
- Passwords generated at runtime (not in Git)
- Stored in Vault (source of truth)
- Available in K8s secret for applications
- Fully automated via Flux CRDs

### Update Database Password

After PostgreSQL is initialized, update the airflow user password to match Vault:

```bash
# Get the password from the secret (synced from Vault via External Secrets)
AIRFLOW_PASSWORD=$(kubectl get secret postgresql-credentials -n postgresql2 -o jsonpath='{.data.airflow-password}' | base64 -d)

# Update the password in PostgreSQL
kubectl exec -n postgresql2 postgresql2-1 -- psql -U postgres -d airflow -c "ALTER USER airflow WITH PASSWORD '$AIRFLOW_PASSWORD';"
```

### Verify External Secrets Integration

```bash
# Check ExternalSecret status
kubectl get externalsecret postgresql-credentials -n postgresql2

# Check that secret is created and synced from Vault
kubectl get secret postgresql-credentials -n postgresql2

# Test database connection with Vault-managed password
kubectl exec -n postgresql2 postgresql2-1 -- psql -U airflow -d airflow -c "SELECT version();"
```
### Static Password with FluxCD + ESO + Vault

1. FluxCD applies YAML → defines:

- Password generator (ESO)

- PushSecret to Vault

- (optional) ExternalSecret to read it back

2. ESO generates a random password (never in Git).

3. PushSecret writes the password to Vault KV (source of truth).

4. (Optional) ExternalSecret syncs Vault → K8s Secret for the app.
