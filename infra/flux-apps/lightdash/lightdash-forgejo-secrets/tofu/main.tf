terraform {
  required_version = ">= 1.0"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.0"
    }
    forgejo = {
      source  = "svalabs/forgejo"
      version = "~> 1.4"
    }
  }
  backend "kubernetes" {
    secret_suffix = "lightdash-forgejo-secrets"
    namespace     = "flux-system"
  }
}

variable "vault_token" {
  type      = string
  sensitive = true
}

provider "vault" {
  address = "http://vault.vault.svc.cluster.local:8200"
  token   = var.vault_token
}

# Lightdash PAT — minted by flux-apps/lightdash/lightdash-pat-creation.
data "vault_kv_secret_v2" "lightdash_pat" {
  mount = "secret"
  name  = "lightdash-pat"
}

# Project UUID — written to secret/lightdash-project.uuid by
# flux-apps/lightdash/lightdash-project-bootstrap (step 6 in job.yaml) at
# the end of every successful create/PATCH. The Flux Kustomization for this
# module dependsOn lightdash-project-bootstrap, so the path exists by the
# time we reach this data source on first reconcile (or on the next 10m
# retry if the first reconcile races the Job).
data "vault_kv_secret_v2" "lightdash_project" {
  mount = "secret"
  name  = "lightdash-project"
}

# Same shape, but for the fortune-dev developer-sandbox project written
# by flux-apps/lightdash/lightdash-project-bootstrap-dev. Surfaced as
# LIGHTDASH_PROJECT_DEV so .forgejo/workflows/lightdash-deploy.yml can
# default pushes to fortune-dev while keeping LIGHTDASH_PROJECT (fortune,
# prod) available for the manual workflow_dispatch promotion path.
data "vault_kv_secret_v2" "lightdash_project_dev" {
  mount = "secret"
  name  = "lightdash-project-dev"
}

# Same dbt user the bootstrap Job + Airflow's dbt pods use. SELECT on
# dev.* is enough for `dbt compile` + Lightdash's own validation query
# during deploy. A least-privilege read-only `lightdash_reader` split-out
# is a future improvement (see lightdash-project-bootstrap/external-secret.yaml).
data "vault_kv_secret_v2" "clickhouse" {
  mount = "secret"
  name  = "clickhouse"
}

# Forgejo admin creds for the API client.
data "vault_kv_secret_v2" "forgejo" {
  mount = "secret"
  name  = "forgejo"
}

provider "forgejo" {
  host     = "http://forgejo-http.forgejo.svc.cluster.local:3000"
  username = data.vault_kv_secret_v2.forgejo.data["admin-username"]
  password = data.vault_kv_secret_v2.forgejo.data["admin-password"]
}

# The fortune repo is owned by
# flux-apps/data-workflows/data-workflows-docker-registry/tofu — only attach
# more Actions secrets here, never re-declare the repo.
data "forgejo_repository" "fortune" {
  owner = "platform-admin"
  name  = "fortune"
}

# Repo-scoped Actions secrets surfaced to .forgejo/workflows/lightdash-*.yml
# as ${{ secrets.LIGHTDASH_API_KEY }}, etc. Vault stays the source of truth:
# rotating any of these in Vault flows into Forgejo on the next 10m
# reconcile interval, then into the next workflow run.
#
# Names match the env vars the Lightdash CLI reads natively
# (LIGHTDASH_API_KEY, LIGHTDASH_PROJECT) so workflows can `env: LIGHTDASH_*:
# ${{ secrets.LIGHTDASH_* }}` without renaming.

resource "forgejo_repository_action_secret" "api_key" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "LIGHTDASH_API_KEY"
  data          = data.vault_kv_secret_v2.lightdash_pat.data["api-token"]
}

resource "forgejo_repository_action_secret" "project" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "LIGHTDASH_PROJECT"
  data          = data.vault_kv_secret_v2.lightdash_project.data["uuid"]
}

resource "forgejo_repository_action_secret" "project_dev" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "LIGHTDASH_PROJECT_DEV"
  data          = data.vault_kv_secret_v2.lightdash_project_dev.data["uuid"]
}

resource "forgejo_repository_action_secret" "clickhouse_username" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "LIGHTDASH_CLICKHOUSE_USERNAME"
  data          = data.vault_kv_secret_v2.clickhouse.data["dbt-username"]
}

resource "forgejo_repository_action_secret" "clickhouse_password" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "LIGHTDASH_CLICKHOUSE_PASSWORD"
  data          = data.vault_kv_secret_v2.clickhouse.data["dbt-password"]
}
