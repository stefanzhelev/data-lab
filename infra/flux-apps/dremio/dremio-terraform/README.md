# Dremio Terraform Provisioning

Provisions Dremio users (admin, airflow, rayazo) and configures the Nessie data catalog source via the Dremio REST API.

## How the automated flow works

The [tofu-controller](https://flux-iac.github.io/tofu-controller/) reconciles the `dremio-terraform` Terraform CR every **10 minutes**:

1. Reads the OpenTofu module from the `flux-system` GitRepository at path `./apps/dremio/dremio-terraform/tofu`
2. Injects variables from the `dremio-terraform-credentials` Secret (synced from Vault via ExternalSecret)
3. Injects inline variables (`dremio_url`, `nessie_endpoint`) — overridden per-environment via Kustomize overlay
4. Runs `tofu plan` and auto-applies if changes are detected
5. Stores state in a Kubernetes Secret (`tfstate-default-dremio-terraform`) in the target namespace

### UAT environment values

| Setting | Value |
|---------|-------|
| Namespace | `epic-mt-uat-dremio-ns` |
| Service Account | `tf-runner` |
| Credentials Secret | `dremio-terraform-credentials` |
| State Secret | `tfstate-default-dremio-terraform` |
| `dremio_url` | `http://dremio-client.epic-mt-uat-dremio-ns.svc.cluster.local:9047` |
| `nessie_endpoint` | `http://nessie.epic-mt-uat-nessie-ns.svc.cluster.local:19120/api/v2` |

### Variables from credentials Secret

`admin_username`, `admin_password`, `airflow_username`, `airflow_password`, `rayazo_username`, `rayazo_password`, `nessie_s3_access_key`, `nessie_s3_secret_key`, `nessie_s3_endpoint`, `nessie_s3_bucket`

## Option A — Manual apply via temporary pod

Spin up a pod with the tf-runner service account and the credentials mounted as env vars:

```bash
NS=epic-mt-uat-dremio-ns
SECRET=dremio-terraform-credentials

kubectl run tf-manual -n "$NS" -it --rm \
  --image=ghcr.io/flux-iac/tf-runner:latest \
  --serviceaccount=tf-runner \
  --env="TF_VAR_dremio_url=http://dremio-client.$NS.svc.cluster.local:9047" \
  --env="TF_VAR_nessie_endpoint=http://nessie.epic-mt-uat-nessie-ns.svc.cluster.local:19120/api/v2" \
  --env="TF_VAR_admin_username=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.admin_username}' | base64 -d)" \
  --env="TF_VAR_admin_password=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.admin_password}' | base64 -d)" \
  --env="TF_VAR_airflow_username=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.airflow_username}' | base64 -d)" \
  --env="TF_VAR_airflow_password=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.airflow_password}' | base64 -d)" \
  --env="TF_VAR_rayazo_username=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.rayazo_username}' | base64 -d)" \
  --env="TF_VAR_rayazo_password=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.rayazo_password}' | base64 -d)" \
  --env="TF_VAR_nessie_s3_access_key=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.nessie_s3_access_key}' | base64 -d)" \
  --env="TF_VAR_nessie_s3_secret_key=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.nessie_s3_secret_key}' | base64 -d)" \
  --env="TF_VAR_nessie_s3_endpoint=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.nessie_s3_endpoint}' | base64 -d)" \
  --env="TF_VAR_nessie_s3_bucket=$(kubectl get secret $SECRET -n $NS -o jsonpath='{.data.nessie_s3_bucket}' | base64 -d)" \
  -- sh -c 'cd /tmp && cp -r /path/to/tofu . && cd tofu && tofu init && tofu apply -auto-approve'
```

> **Note:** You'll need the tofu module files available inside the pod. Either `kubectl cp` them in or clone the repo.

## Option B — Force re-apply via state reset

Delete the state and plan secrets so the controller re-plans from scratch on the next reconciliation cycle:

```bash
NS=epic-mt-uat-dremio-ns

kubectl delete secret tfstate-default-dremio-terraform -n "$NS" --ignore-not-found
kubectl delete secret tfplan-default-dremio-terraform -n "$NS" --ignore-not-found
```

The controller will detect the missing state within **10 minutes** (or on next retry at 1m intervals) and perform a full `tofu plan` + `tofu apply`.

To trigger reconciliation immediately:

```bash
flux reconcile source git flux-system
```

## How to monitor

```bash
# Check Terraform CR status
kubectl get terraform -n epic-mt-uat-dremio-ns

# Detailed status with conditions
kubectl describe terraform dremio-terraform -n epic-mt-uat-dremio-ns

# tofu-controller logs
kubectl logs -n flux-system deploy/tofu-controller -f

# Runner pod logs (while a plan/apply is in progress)
kubectl logs -n epic-mt-uat-dremio-ns -l app=tf-runner -f
```
