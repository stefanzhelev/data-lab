# Airflow

Apache Airflow workflow orchestration platform with CeleryExecutor.

## Access

### Web UI (Port-forward)
```bash
kubectl port-forward svc/airflow-v7-api-server 8080:8080 -n airflow-v7
```
URL: http://localhost:8080

### Flower UI (Celery monitoring)
```bash
kubectl port-forward svc/airflow-v7-flower 5555:5555 -n airflow-v7
```
URL: http://localhost:5555
