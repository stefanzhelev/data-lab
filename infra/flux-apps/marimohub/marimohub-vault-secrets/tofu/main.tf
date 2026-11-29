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
    secret_suffix = "marimohub-vault-secrets"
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

# MARIMOHUB_AUTH_SESSION_SECRET: HS256 key signing the session cookie
# (>= 32 bytes). Rotating it only logs everyone out.
resource "random_bytes" "session_secret" {
  length = 32
}

# MARIMOHUB_SECRETS_KEK: 32-byte key encrypting inline integration secrets
# stored in the bucket. Losing or rotating it makes those values
# unrecoverable — never taint this resource.
resource "random_bytes" "secrets_kek" {
  length = 32
}

resource "vault_kv_secret_v2" "marimohub" {
  mount = "secret"
  name  = "marimohub"
  data_json = jsonencode({
    "session-secret" = random_bytes.session_secret.hex
    "secrets-kek"    = random_bytes.secrets_kek.hex
  })
}
