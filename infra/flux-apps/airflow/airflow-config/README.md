
## Port Forwarding

### Airflow v7 Web UI

```shell
# Access Airflow v7 web UI (default port)
kubectl port-forward -n airflow-v7 svc/airflow-v7-api-server 8080:8080

# If port 8080 is in use, use an alternative port
kubectl port-forward -n airflow-v7 svc/airflow-v7-api-server 8081:8080
```

After port-forwarding, access the Airflow UI at http://localhost:8080 (or http://localhost:8081 if using alternative port).
Default credentials: username `admin`, password `admin`

### Known issues
Airflow 3.0.2 has a uvicorn multiprocessing bug where worker processes die immediately when using multiple workers (-w 4).
Fix applied: Set apiServer.args to use single worker mode (-w 1).
