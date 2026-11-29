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
    secret_suffix = "airflow-vault-secrets"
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

resource "random_password" "db" {
  length  = 32
  special = false
}

resource "random_password" "redis" {
  length  = 32
  special = false
}

resource "random_password" "jwt" {
  length  = 64
  special = false
}

resource "random_password" "api_secret" {
  length  = 64
  special = false
}

resource "random_password" "admin" {
  length  = 24
  special = false
}

# Airflow Fernet key must be 32 random bytes, URL-safe base64-encoded.
resource "random_bytes" "fernet" {
  length = 32
}

resource "vault_kv_secret_v2" "airflow" {
  mount = "secret"
  name  = "airflow"

  data_json = jsonencode({
    "pg-database"    = "airflow"
    "pg-username"    = "airflow"
    "pg-password"    = random_password.db.result
    "redis-password" = random_password.redis.result
    "fernet-key"     = random_bytes.fernet.base64
    "jwt-secret"     = random_password.jwt.result
    "api-secret-key" = random_password.api_secret.result
    "admin-username" = "admin"
    "admin-password" = random_password.admin.result
  })
}
