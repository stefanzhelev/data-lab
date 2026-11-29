# MinIO

S3-compatible object storage.

## Access

### Console UI (Port-forward)
```bash
kubectl port-forward svc/minio 9006:9006 -n minio
```
URL: http://localhost:9006

### API (Port-forward)
```bash
kubectl port-forward svc/minio 9003:9003 -n minio
```
URL: http://localhost:9003
