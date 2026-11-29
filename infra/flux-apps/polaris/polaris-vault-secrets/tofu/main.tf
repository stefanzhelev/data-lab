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
    secret_suffix = "polaris-vault-secrets"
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

# Postgres role password for the Polaris metastore. special=false keeps it
# safe to embed in a JDBC URL / env var. Consumed by:
#   - polaris-database/tofu            (creates the role with this password)
#   - polaris-config external-secret   (JDBC creds for server + bootstrap Job)
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "polaris_db" {
  mount = "secret"
  name  = "polaris-db"

  data_json = jsonencode({
    "pg-host"     = "cnpg18-rw.cnpg.svc.cluster.local"
    "pg-port"     = "5432"
    "pg-database" = "polaris"
    "pg-username" = "polaris"
    "pg-password" = random_password.db.result
  })
}

# Root principal credentials for the POLARIS realm. The bootstrap Job seeds
# the realm with exactly these (polaris-admin bootstrap --credentials-file),
# so they are known up front instead of printed once to a Job log. Same shape
# Polaris generates natively: 16-hex client id, 32-hex secret.
resource "random_id" "root_client_id" {
  byte_length = 8
}

resource "random_id" "root_client_secret" {
  byte_length = 16
}

# Symmetric key the token broker signs OAuth access tokens with. Without a
# persisted key the chart generates one per pod, so every restart would
# invalidate outstanding tokens and multiple replicas would reject each
# other's tokens.
resource "random_password" "token_broker_key" {
  length  = 64
  special = false
}

resource "vault_kv_secret_v2" "polaris" {
  mount = "secret"
  name  = "polaris"

  data_json = jsonencode({
    "realm"              = "POLARIS"
    "root-client-id"     = random_id.root_client_id.hex
    "root-client-secret" = random_id.root_client_secret.hex
    "token-broker-key"   = random_password.token_broker_key.result
  })
}
