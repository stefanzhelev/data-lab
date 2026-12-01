# infra

Everything data-lab needs outside the repo, in one OpenTofu root applied locally. One file per provider.

| File | Manages |
|---|---|
| `cloudflare.tf` | R2 bucket (imported), its CORS policy, rewrite of `data.stefanzhelev.com/` → `/index.html`; Pages project `stefanzhelev-datalab` (`var.pages_project`, the static HTML site at the root) with `lab.stefanzhelev.com`, and one project per BI tool, `stefanzhelev-datalab-{evidence,marimo,observable}`, that the root forwards `/<tool>/*` to; two scoped API tokens for CI |
| `github.tf` | the Actions secrets the workflows read; `testpypi` and `pypi` environments (`pypi` needs your approval) |

The CI tokens are minted here and written straight into GitHub secrets, so no credential is ever copied by hand:

| Secret | Value |
|---|---|
| `CLOUDFLARE_API_TOKEN` | token limited to Pages Write; used by the `deploy` job in `ci.yml` |
| `R2_ACCESS_KEY_ID` / `R2_SECRET_ACCESS_KEY` | token limited to object read/write on the bucket (ID / SHA-256 of value); used by the `deploy` job in `ci.yml` to upload files over Pages' 25 MiB limit to `lab-assets/` |
| `CLOUDFLARE_ACCOUNT_ID`, `R2_BUCKET` | from `terraform.tfvars` |

Not managed: the bucket's custom domain `data.stefanzhelev.com` (the provider can't import it), and the PyPI pending publishers (PyPI has no provider).

## Apply

`data-lab/.envrc` (direnv) sets all of the below from `.env` and the Keychain. Without direnv, export them by hand.
The GitHub token is a required variable on purpose, so tofu never runs as whatever `GH_TOKEN` the shell happens to have.

```bash
cp backend.hcl.example backend.hcl && cp terraform.tfvars.example terraform.tfvars   # fill in
export CLOUDFLARE_API_TOKEN=...          # R2, Pages, DNS, Zone Rulesets edit + Account API Tokens edit
export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=...           # R2 S3 keys for the state bucket
export TF_VAR_state_passphrase="$(security find-generic-password -s tofu-data-lab -w)"
export TF_VAR_github_token="$(security find-generic-password -s gh-stefanzhelev -w)"
tofu init -backend-config=backend.hcl && tofu plan && tofu apply
```

The state contains the minted tokens and is encrypted with that passphrase. Create it once with
`security add-generic-password -a "$USER" -s tofu-data-lab -w "$(openssl rand -base64 32)"`; without it the state can't be read.

## Flux (showcase, not applied from here)

`flux-apps/` and `flux-clusters/dev/` are a copy of the data platform part of a self-hosted GitOps cluster
(Talos on Hetzner, reconciled by Flux). They are here to read, not to apply: no cluster reconciles from this repo.
The `path:` values are relative to the data-lab root (`./infra/flux-clusters/dev/...`, `./infra/flux-apps/...`), and
names, accounts and buckets are generic placeholders (`example-org`, `example.com`, `example-<bucket>`).

| Folder | What it shows |
|---|---|
| `flux-apps/<app>/` | the base for each app: HelmRelease or manifests, plus OpenTofu modules run by tofu-controller (`*-database`, `*-vault-secrets`, `*-authentik-app`, `*-docker-registry`) |
| `flux-clusters/dev/apps/` | the cluster overlays, and `apps.yaml`: the Flux Kustomizations in sync waves, with `dependsOn` ordering |

Apps: orchestration (airflow, dagster, data-workflows, temporal), transform and quality (dbt-docs, elementary, qod),
BI and notebooks (evidence, lightdash, lightdash-stocks, marimohub), storage and lakehouse (clickhouse with backup and
restore, cloudnative-pg, ducklake, polaris, dremio, nessie, minio, postgresql), streaming (redpanda), vectors (qdrant).

Not copied: the platform apps these depend on (authentik, vault, external-secrets, traefik, harbor, forgejo,
tofu-controller, grafana), so `dependsOn` entries naming them were removed from `apps.yaml`. The cluster's Terraform and
`flux-clusters/common/` were not copied either, so `cluster-create.sh` and `cluster-destroy.sh` are for reading only.
No secrets are in the copy: every credential is read from Vault through External Secrets at runtime, and
`.gitignore` keeps generated state, kubeconfig and tfvars out.
