# PostgreSQL

CloudNative PG managed PostgreSQL cluster.

## Access

### Database (Port-forward)
```bash
kubectl port-forward svc/postgresql2-rw 5432:5432 -n postgresql2
```
URL: `postgresql://localhost:5432`

### Connection
```bash
psql -h localhost -p 5432 -U postgres
```
