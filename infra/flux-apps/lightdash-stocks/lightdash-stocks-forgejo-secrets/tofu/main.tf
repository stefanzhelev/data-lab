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
    secret_suffix = "lightdash-stocks-forgejo-secrets"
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

# Lightdash PAT — minted by flux-apps/lightdash-stocks/lightdash-stocks-pat-creation.
data "vault_kv_secret_v2" "lightdash_pat" {
  mount = "secret"
  name  = "lightdash-stocks-pat"
}

# Project UUID — written to secret/lightdash-stocks-project.uuid by
# flux-apps/lightdash-stocks/lightdash-stocks-project-bootstrap (final step in
# job.yaml) at the end of every successful create/PATCH. The Flux Kustomization
# for this module dependsOn lightdash-stocks-project-bootstrap, so the path
# exists by the time we reach this data source on first reconcile (or on the
# next 10m retry if the first reconcile races the Job).
data "vault_kv_secret_v2" "lightdash_project" {
  mount = "secret"
  name  = "lightdash-stocks-project"
}

# The stocks ClickHouse user (secret/clickhouse stocks-username/stocks-password,
# provisioned by flux-apps/stocks/stocks-database) — same one the bootstrap Job
# and Dagster's dbt assets use. It is scoped to the stocks* databases, so SELECT
# on stocks__mart works for `dbt compile` + Lightdash's validation query during
# deploy. NOT the dbt-* keys (those are the fortune user, no stocks access).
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

# The stocks repo is owned by flux-apps/stocks (stocks-docker-registry/tofu
# registers it) — only attach more Actions secrets here, never re-declare the
# repo. Pushed to Forgejo as platform-admin/stocks (dual remote with GitHub
# example-org/stocks).
data "forgejo_repository" "stocks" {
  owner = "platform-admin"
  name  = "stocks"
}

# Repo-scoped Actions secrets surfaced to .forgejo/workflows/lightdash-deploy.yml
# as ${{ secrets.LIGHTDASH_API_KEY }}, etc. Vault stays the source of truth:
# rotating any of these in Vault flows into Forgejo on the next 10m reconcile
# interval, then into the next workflow run.
#
# Names match the env vars the Lightdash CLI reads natively (LIGHTDASH_API_KEY,
# LIGHTDASH_PROJECT) so workflows can `env: LIGHTDASH_*: ${{ secrets.LIGHTDASH_* }}`
# without renaming.

resource "forgejo_repository_action_secret" "api_key" {
  repository_id = data.forgejo_repository.stocks.id
  name          = "LIGHTDASH_API_KEY"
  data          = data.vault_kv_secret_v2.lightdash_pat.data["api-token"]
}

resource "forgejo_repository_action_secret" "project" {
  repository_id = data.forgejo_repository.stocks.id
  name          = "LIGHTDASH_PROJECT"
  data          = data.vault_kv_secret_v2.lightdash_project.data["uuid"]
}

resource "forgejo_repository_action_secret" "clickhouse_username" {
  repository_id = data.forgejo_repository.stocks.id
  name          = "LIGHTDASH_CLICKHOUSE_USERNAME"
  data          = data.vault_kv_secret_v2.clickhouse.data["stocks-username"]
}

resource "forgejo_repository_action_secret" "clickhouse_password" {
  repository_id = data.forgejo_repository.stocks.id
  name          = "LIGHTDASH_CLICKHOUSE_PASSWORD"
  data          = data.vault_kv_secret_v2.clickhouse.data["stocks-password"]
}
