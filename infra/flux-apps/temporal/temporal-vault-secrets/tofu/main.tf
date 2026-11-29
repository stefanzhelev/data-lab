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
    secret_suffix = "temporal-vault-secrets"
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

# 🚨 `special = false` is not cosmetic. Temporal's own config takes the password from
# an env var, but temporal-sql-tool and every operator who ever debugs this reach it
# through a DSN, and an unescaped `/`, `@` or `#` truncates a connection string
# silently. 32 alphanumerics keeps the entropy and removes the class of bug.
resource "random_password" "db" {
  length  = 32
  special = false
}

# secret/temporal — read by:
#   - flux-apps/temporal/temporal-database (creates the role WITH this password)
#   - flux-apps/temporal/temporal-config/external-secret.yaml (hands it to the server
#     and to the schema job as `password`)
#
# 🚨 TWO DATABASES, ONE ROLE. Temporal keeps its mutable state and its visibility
# index in separate databases and will not share one; `temporal_visibility` is not
# optional and not a nicety. Naming both here keeps the database module and the Helm
# values from drifting to different spellings of the same thing.
resource "vault_kv_secret_v2" "temporal" {
  mount = "secret"
  name  = "temporal"

  data_json = jsonencode({
    "db-username"        = "temporal"
    "db-password"        = random_password.db.result
    "db-name"            = "temporal"
    "visibility-db-name" = "temporal_visibility"
  })
}
