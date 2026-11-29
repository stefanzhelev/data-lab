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
    secret_suffix = "clickhouse-vault-secrets"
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

resource "random_password" "admin" {
  length  = 32
  special = false
}

# Dedicated service users for scrapy (ingestion) and dbt (transformations).
# Each gets its own database-level grants inside the ClickHouseInstallation so
# we don't hand the admin credential to every workload.
resource "random_password" "scrapy" {
  length  = 32
  special = false
}

resource "random_password" "dbt" {
  length  = 32
  special = false
}

# Service user for the `stocks` project (a separate tenant on the shared
# platform). One user does both dlt ingestion into stocks__raw and dbt
# transforms into stocks__{sources,calc,mart}; its grants are scoped to the
# stocks* databases only (flux-apps/stocks/stocks-database), so it can never
# touch the fortune (prod__*/dev__*) data.
resource "random_password" "stocks" {
  length  = 32
  special = false
}

# Service user for the `futures` project (a third tenant on the shared platform).
# dbt transforms into futures__{sources,calc,mart} and reads the futures__raw
# s3() views over the Hetzner parquet; its grants are scoped to the futures*
# databases only (flux-apps/futures/futures-database), so it can touch neither
# the stocks nor the fortune data.
resource "random_password" "futures" {
  length  = 32
  special = false
}

resource "vault_kv_secret_v2" "clickhouse" {
  mount = "secret"
  name  = "clickhouse"

  data_json = jsonencode({
    "admin-username"   = "admin"
    "admin-password"   = random_password.admin.result
    "scrapy-username"  = "scrapy"
    "scrapy-password"  = random_password.scrapy.result
    "dbt-username"     = "dbt"
    "dbt-password"     = random_password.dbt.result
    "stocks-username"  = "stocks"
    "stocks-password"  = random_password.stocks.result
    "futures-username" = "futures"
    "futures-password" = random_password.futures.result
  })
}
