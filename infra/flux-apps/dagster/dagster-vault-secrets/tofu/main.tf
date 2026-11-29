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
    secret_suffix = "dagster-vault-secrets"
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

# Dagster OSS stores run/event/schedule history in PostgreSQL — this is the
# only credential it needs. Generated once here so HelmRelease upgrades never
# rotate it (which would orphan the CNPG role created by dagster-database).
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "dagster" {
  mount = "secret"
  name  = "dagster"

  data_json = jsonencode({
    "pg-database" = "dagster"
    "pg-username" = "dagster"
    "pg-password" = random_password.db.result
  })
}
