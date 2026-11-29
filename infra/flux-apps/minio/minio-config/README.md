# MinIO Distributed Storage Kustomization

This kustomization deploys a distributed MinIO object storage cluster with 4 replicas and credentials managed through HashiCorp Vault via the External Secrets Operator.

## Components

- **Namespace**: `minio`
- **Mode**: Distributed (4 replicas)
- **Services**:
  - ClusterIP service for load-balanced access
  - Headless service for StatefulSet pod DNS
- **API Port**: 9003
- **Console Port**: 9006
- **Storage**: 100Gi per replica (400Gi total)
- **Secrets**: Managed via External Secrets Operator (Vault)

## Architecture

MinIO distributed mode provides high availability and data protection:
- **4 replicas** for redundancy
- **Erasure coding** for data protection
- **Load balancing** across all nodes
- **Automatic healing** of failed drives/nodes

## Prerequisites

1. External Secrets Operator installed and configured
2. ClusterSecretStore `vault-backend` configured
3. MinIO credentials stored in Vault
4. Sufficient storage for 4x 100Gi PVCs (400Gi total)

## Vault Configuration

### Required Secret Path

The ExternalSecret expects secrets at: `secret/minio`

### Required Secret Fields

- `root-user`: MinIO root username (e.g., `admin`)
- `root-password`: MinIO root password (minimum 8 characters)

### Option 1: Add to Vault Init Script

Add the following to `apps/vault/vault-config/secrets-init.sh`:

1. Add secret path configuration (after line 16):
```bash
VAULT_SECRET_PATH_MINIO="secret/minio"
```

2. Add secret checking logic (after SFTP secret checking):
```bash
MINIO_ROOT_USER=$(kubectl exec -n ${VAULT_NAMESPACE} ${VAULT_POD} -- vault kv get -field=root-user ${VAULT_SECRET_PATH_MINIO} 2>/dev/null || echo "")
MINIO_ROOT_PASSWORD=$(kubectl exec -n ${VAULT_NAMESPACE} ${VAULT_POD} -- vault kv get -field=root-password ${VAULT_SECRET_PATH_MINIO} 2>/dev/null || echo "")
```

3. Add update flag (after NEEDS_UPDATE_SFTP):
```bash
NEEDS_UPDATE_MINIO=false
```

4. Add secret generation logic (after SFTP secret generation):
```bash
# Handle MinIO credentials
if [ -z "${MINIO_ROOT_USER}" ]; then
    print_info "Setting default MinIO root user..."
    MINIO_ROOT_USER="admin"
    NEEDS_UPDATE_MINIO=true
else
    print_info "MinIO root user already exists in Vault."
fi

if [ -z "${MINIO_ROOT_PASSWORD}" ]; then
    print_info "Generating MinIO root password..."
    MINIO_ROOT_PASSWORD=$(generate_password)
    NEEDS_UPDATE_MINIO=true
else
    print_info "MinIO root password already exists in Vault."
fi
```

5. Add secret storage logic (after SFTP secret storage):
```bash
# Update MinIO secrets in Vault if needed
if [ "${NEEDS_UPDATE_MINIO}" = true ]; then
    print_info "Updating MinIO secrets in Vault..."
    kubectl exec -n ${VAULT_NAMESPACE} ${VAULT_POD} -- vault kv put ${VAULT_SECRET_PATH_MINIO} \
        root-user="${MINIO_ROOT_USER}" \
        root-password="${MINIO_ROOT_PASSWORD}" > /dev/null 2>&1

    if [ $? -eq 0 ]; then
        print_info "✅ MinIO secrets stored in Vault at ${VAULT_SECRET_PATH_MINIO}"
    else
        print_error "Failed to store MinIO secrets in Vault."
        exit 1
    fi
else
    print_info "MinIO secrets already initialized."
fi
```

6. Add verification step to output:
```bash
echo "     kubectl exec -n ${VAULT_NAMESPACE} ${VAULT_POD} -- vault kv get ${VAULT_SECRET_PATH_MINIO}"
```

### Option 2: Manually Add Secrets to Vault

```bash
kubectl exec -n vault vault-0 -- vault kv put secret/minio \
    root-user="admin" \
    root-password="YOUR_SECURE_PASSWORD_HERE"
```

**Verify the secrets:**
```bash
kubectl exec -n vault vault-0 -- vault kv get secret/minio
```

## Deployment

### Using FluxCD

Add to your cluster's infrastructure kustomization (e.g., `clusters/local/infrastructure.yaml`):

```yaml
---
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
  name: minio
  namespace: flux-system
spec:
  interval: 10m
  path: ./clusters/local/apps/minio
  prune: true
  sourceRef:
    kind: GitRepository
    name: flux-system
  dependsOn:
    - name: external-secrets-cr
```

### Manual Deployment

```bash
kubectl apply -k apps/minio
```

## Accessing MinIO

### MinIO API (S3-compatible)

**From within the cluster:**
```
http://minio.minio.svc.cluster.local:9003
```

**Example with AWS CLI:**
```bash
aws --endpoint-url http://minio.minio.svc.cluster.local:9003 \
    s3 ls
```

### MinIO Console (Web UI)

**From within the cluster:**
```
http://minio.minio.svc.cluster.local:9006
```

**Port-forward for local access:**
```bash
kubectl port-forward -n minio svc/minio 9006:9006
```
Then access: http://localhost:9006

### MinIO Client (mc)

```bash
# Configure alias
mc alias set local http://minio.minio.svc.cluster.local:9003 admin YOUR_PASSWORD

# List buckets
mc ls local

# Create bucket
mc mb local/mybucket

# Upload file
mc cp file.txt local/mybucket/
```

## Storage Configuration

Each of the 4 MinIO pods has its own PersistentVolumeClaim:
- **PVC Name Pattern**: `data-minio-{0,1,2,3}`
- **Size**: 100Gi each
- **Total Storage**: 400Gi raw (with erasure coding providing fault tolerance)

### Checking PVCs

```bash
kubectl get pvc -n minio
```

## Distributed Mode Details

MinIO distributed mode with 4 nodes provides:
- **Parity**: 2 drives can fail without data loss (EC:2)
- **Read Quorum**: 2 drives
- **Write Quorum**: 3 drives
- **Automatic healing**: Failed drives are automatically healed when replaced

## Configuration Values

| Configuration | Value | Location |
|---------------|-------|----------|
| Namespace | `minio` | `namespace.yaml` |
| Replicas | 4 | `statefulset.yaml` |
| Image | `bitnami/minio:2024.11.7` | `statefulset.yaml` |
| API Port | 9003 | `service.yaml` |
| Console Port | 9006 | `service.yaml` |
| Storage per Pod | 100Gi | `statefulset.yaml` |
| Total Storage | 400Gi raw | - |
| Memory Requests | 1Gi | `statefulset.yaml` |
| Memory Limits | 4Gi | `statefulset.yaml` |
| CPU Requests | 500m | `statefulset.yaml` |
| CPU Limits | 2000m | `statefulset.yaml` |

## Troubleshooting

### Check ExternalSecret Status

```bash
kubectl get externalsecret -n minio
kubectl describe externalsecret minio-credentials -n minio
```

### Check StatefulSet and Pods

```bash
kubectl get statefulset -n minio
kubectl get pods -n minio
kubectl describe pod minio-0 -n minio
```

### Check Pod Logs

```bash
# Individual pod
kubectl logs -n minio minio-0

# All pods
kubectl logs -n minio -l app=minio --tail=50
```

### Check Services

```bash
kubectl get svc -n minio
```

### Common Issues

**Pods stuck in Pending:**
- Check PVC status: `kubectl get pvc -n minio`
- Verify sufficient storage is available
- Check storage class configuration

**Pods in CrashLoopBackOff:**
- Check ExternalSecret has created credentials
- Verify Vault secrets are properly configured
- Check pod logs for specific errors

**Cannot access MinIO Console:**
- Verify service is running: `kubectl get svc -n minio`
- Check pod readiness: `kubectl get pods -n minio`
- Use port-forward for local access

**Distributed mode not working:**
- Ensure all 4 pods are running and ready
- Check that headless service DNS is resolving
- Verify MINIO_DISTRIBUTED_NODES env var is correct

### Verify Distributed Mode

```bash
# Check MinIO server status
kubectl exec -n minio minio-0 -- mc admin info local

# Check cluster health
kubectl exec -n minio minio-0 -- mc admin heal local
```

## Scaling Considerations

**Important**: MinIO distributed mode requires that you start with the final number of nodes. You cannot easily scale a MinIO distributed deployment after creation. If you need more storage:

1. **Increase PVC size** (if storage class supports it):
   ```bash
   kubectl edit pvc data-minio-0 -n minio
   # Update storage size
   ```

2. **Add a new server pool** (advanced):
   - Deploy additional StatefulSet
   - Configure as new pool in existing cluster

## Security Considerations

1. **Root Credentials**: Stored in Vault, never in Git
2. **Access Control**: Configure IAM policies via MinIO Console
3. **TLS**: Consider enabling TLS for production
4. **Network Policies**: Restrict access to MinIO ports
5. **Bucket Policies**: Set appropriate bucket access policies

## Backup and Recovery

MinIO distributed mode provides automatic data protection, but regular backups are recommended:

```bash
# Backup using mc mirror
mc mirror local/mybucket /backup/location/

# Restore
mc mirror /backup/location/ local/mybucket/
```

## Performance Tuning

For better performance in distributed mode:
- Use local SSDs for storage
- Ensure sufficient network bandwidth between nodes
- Adjust resource limits based on workload
- Configure appropriate bucket lifecycle policies
