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
    secret_suffix = "cnpg-vault-secrets"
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

resource "random_password" "superuser" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "postgresql" {
  mount = "secret"
  name  = "postgresql"

  data_json = jsonencode({
    "postgres-username" = "postgres"
    "postgres-password" = random_password.superuser.result
  })
}
