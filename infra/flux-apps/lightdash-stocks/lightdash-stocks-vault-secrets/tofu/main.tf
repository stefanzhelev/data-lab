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
    secret_suffix = "lightdash-stocks-vault-secrets"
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

# LIGHTDASH_SECRET signs session cookies and encrypts user-supplied warehouse
# credentials at rest in the Lightdash Postgres. Pre-generated and stored in
# Vault so HelmRelease upgrades don't rotate it (which would invalidate every
# encrypted credential and sign all users out).
resource "random_password" "lightdash_secret" {
  length  = 48
  special = false
}

resource "random_password" "db" {
  length  = 32
  special = false
}

# Bootstrap admin user — Lightdash community has no env-var-driven admin
# bootstrap (LD_SETUP_ADMIN_* is Enterprise-only). Instead we register the
# admin via /api/v1/user from the lightdash-stocks-pat-creation Job; that endpoint
# only succeeds against an empty database, so the DB name is also bumped
# (lightdash → lightdash_v2) below to give us a clean slate.
resource "random_password" "admin" {
  length  = 24
  special = false
}

resource "vault_kv_secret_v2" "lightdash" {
  mount = "secret"
  name  = "lightdash-stocks"

  data_json = jsonencode({
    "lightdash-secret" = random_password.lightdash_secret.result
    # pg-database bumped (v2 → v3) again because an OIDC user signed in
    # before the lightdash-stocks-pat-creation Job ran and claimed the first-user-
    # becomes-org-admin slot, blocking the Job's POST /api/v1/user. Old
    # `lightdash`, `lightdash_v2`, `lightdash_stocks` databases remain in CNPG
    # (orphaned) — drop manually once the new one is healthy.
    "pg-database" = "lightdash_stocks_v5"
    # Distinct CNPG role from the internal instance's `lightdash` (shared
    # cluster) — must match db_user in lightdash-stocks-database/terraform.yaml.
    "pg-username"    = "lightdash_stocks"
    "pg-password"    = random_password.db.result
    "admin-email"    = "lightdash-admin@example.com"
    "admin-name"     = "Lightdash Admin"
    "admin-password" = random_password.admin.result
  })
}
