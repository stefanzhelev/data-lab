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
    secret_suffix = "qdrant-vault-secrets"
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

# Service API key for self-hosted Qdrant. Random + auto-generated, so it lives in
# this in-cluster module rather than the laptop-run central vault module (which
# is reserved for human-provided secrets) — same split as honcho-vault-secrets.
# special=false keeps it header-safe so it can be passed verbatim as the
# `api-key` request header and the QDRANT__SERVICE__API_KEY env var.
resource "random_password" "api_key" {
  length  = 48
  special = false
}

# secret/qdrant is the single source of truth for the Qdrant connection.
# Consumed by:
#   - qdrant-config external-secret    -> QDRANT__SERVICE__API_KEY on the server
#   - hermes-vector-db external-secret  -> QDRANT_URL/API_KEY/COLLECTION for hermes
# Qdrant has no users or databases: the only namespace is a collection, so the
# `hermes` collection name lives here too (created by the hermes-vector-db
# bootstrap CronJob). url points at the in-cluster ClusterIP Service (REST 6333).
resource "vault_kv_secret_v2" "qdrant" {
  mount = "secret"
  name  = "qdrant"

  data_json = jsonencode({
    "api-key"    = random_password.api_key.result
    "url"        = "http://qdrant.qdrant.svc.cluster.local:6333"
    "collection" = "hermes"
  })
}
