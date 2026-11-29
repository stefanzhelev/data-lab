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
    secret_suffix = "evidence-vault-secrets"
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

# Read-only ClickHouse user used by the evidence.dev build job (yarn build runs
# `evidence sources`, which queries dev__mart at build time and bakes the
# results into the static site). Username is fixed; password rotates only by
# replacing this random_password resource. The user + grants are created in
# flux-apps/evidence/evidence-database/tofu (clickhousedbops); the same module
# also exposes the credentials as Forgejo Actions secrets so the workflow can
# inject them into `EVIDENCE_SOURCE__clickhouse__*` env vars at build time.
resource "random_password" "clickhouse" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "evidence" {
  mount = "secret"
  name  = "evidence"

  data_json = jsonencode({
    "clickhouse-username" = "evidence"
    "clickhouse-password" = random_password.clickhouse.result
  })
}
