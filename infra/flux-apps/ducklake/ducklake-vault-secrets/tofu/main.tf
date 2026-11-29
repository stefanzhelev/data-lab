terraform {
  required_version = ">= 1.0"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "ducklake-vault-secrets"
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

# Postgres role password for the DuckLake catalog. special=false keeps it safe
# to embed in a libpq connection string (ATTACH 'ducklake:postgres:...').
# Consumed by:
#   - ducklake-database/tofu           (creates the role with this password)
#   - ducklake-config external-secret  (catalog init / smoke-test Job)
#   - any DuckDB client that attaches the lake
resource "random_password" "db" {
  length  = 32
  special = false
}

# data-path and metadata-schema live here too so every client attaches with
# the same values: DATA_PATH is persisted in the catalog on first ATTACH.
#
# Names follow QOD's contract, since QOD serves this lake as tenant `fortune`,
# database `lake` (flux-apps/qod): QOD forces a DuckLake catalog database's
# name to `<tenant>_<name>`, and refuses (or can't branch) a data path at a
# bucket root, hence `fortune_lake` and the `lake/` prefix. metadata-schema is
# `public` because QOD's nodes ATTACH with no METADATA_SCHEMA (DuckLake's
# default, public): any other value gives QOD a second, separate catalog.
resource "vault_kv_secret_v2" "ducklake_db" {
  mount = "secret"
  name  = "ducklake-db"

  data_json = jsonencode({
    "pg-host"         = "cnpg18-rw.cnpg.svc.cluster.local"
    "pg-port"         = "5432"
    "pg-database"     = "fortune_lake"
    "pg-username"     = "ducklake"
    "pg-password"     = random_password.db.result
    "metadata-schema" = "public"
    "data-path"       = "s3://example-ducklake/lake/"
  })
}
