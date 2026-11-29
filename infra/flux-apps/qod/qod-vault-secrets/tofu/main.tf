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
    secret_suffix = "qod-vault-secrets"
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

# Password of the `qod` Postgres role that owns QOD's control-plane database
# (qodstate_* tables). Consumed by qod-database/tofu (creates the role) and the
# qod-config ExternalSecret (QOD_PG_PASSWORD).
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "qod_db" {
  mount = "secret"
  name  = "qod-db"

  data_json = jsonencode({
    "pg-host"     = "cnpg18-rw.cnpg.svc.cluster.local"
    "pg-port"     = "5432"
    "pg-database" = "qod"
    "pg-username" = "qod"
    "pg-password" = random_password.db.result
  })
}

# Break-glass superuser for the QOD admin UI / REST / CLI. QOD seeds it (and the
# SSO superuser named in the HelmRelease's admin.username) into qodstate_user on
# FIRST BOOT ONLY: rotating this value does not rotate the live password — use
# `qod auth change-password` (or `qod admin reset-password` with DB access).
resource "random_password" "admin" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "qod" {
  mount = "secret"
  name  = "qod"

  data_json = jsonencode({
    "admin-username" = "admin"
    "admin-password" = random_password.admin.result
  })
}
