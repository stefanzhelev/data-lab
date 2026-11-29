terraform {
  required_version = ">= 1.0"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.0"
    }
    clickhousedbops = {
      source  = "ClickHouse/clickhousedbops"
      version = "~> 1.9"
    }
  }
  backend "kubernetes" {
    secret_suffix = "data-workflows-database"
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

# Read the ClickHouse credentials written by flux-apps/clickhouse/clickhouse-vault-secrets.
# Admin creds let this module connect as a privileged operator; scrapy/dbt
# passwords are hashed and installed against the users created below.
data "vault_kv_secret_v2" "clickhouse" {
  mount = "secret"
  name  = "clickhouse"
}

provider "clickhousedbops" {
  host     = "clickhouse-clickhouse.clickhouse.svc.cluster.local"
  port     = 8123
  protocol = "http"
  auth_config = {
    # `basicauth` is the only strategy supported when protocol is "http" (see
    # https://registry.terraform.io/providers/ClickHouse/clickhousedbops/latest
    # — `password` is the native-protocol name). `native`/`nativesecure` use
    # `password` instead.
    strategy = "basicauth"
    username = data.vault_kv_secret_v2.clickhouse.data["admin-username"]
    password = data.vault_kv_secret_v2.clickhouse.data["admin-password"]
  }
}

resource "clickhousedbops_database" "prod_raw" {
  # Name convention comes from dbt: `target.schema ~ '__raw'` (see
  # dbt/macros/setup.sql). For the `prod` profile target this is `prod__raw`,
  # which is also the database the Scrapy ingestion writes to
  # (airflow-dags/bet365_scrapy.py CLICKHOUSE_DATABASE env).
  name = "prod__raw"
}

# dev__raw is the seed-destination schema for the `dev` developer sandbox
# (+schema: raw in dbt_project.yml). Scrapy never writes here — bet365
# sources are remapped to read from prod__raw when target.name=='dev'
# (see dbt/models/raw/betsapi/properties.yml). Without this database,
# dbt seeds materialised by dev runs would fail with "Database dev__raw
# does not exist".
resource "clickhousedbops_database" "dev_raw" {
  name = "dev__raw"
}

# dbt-clickhouse issues CREATE DATABASE IF NOT EXISTS for `target.schema`
# (= "dev") on every run. Without the database existing the run fails before
# any model is materialized. The per-layer schemas come from
# dbt/macros/generate_schema_name.sql, which prepends `dev__` to each
# config.schema in dbt_project.yml.
locals {
  dbt_databases = [
    # `prod` is the production target. Scrapy lands raw data in prod__raw;
    # dbt --target prod materialises sources/calculations/mart/elementary
    # downstream; the `fortune` Lightdash project's warehouse points here.
    "prod",
    "prod__sources",
    "prod__calculations",
    "prod__mart",
    "prod__elementary",
    # `dev` is the developer-sandbox target (target=dev in
    # dbt/profiles.yml, the default of the `fortune` profile). The bet365
    # sources are remapped to read from prod__raw (Scrapy never writes
    # to dev__raw — see dbt/models/raw/betsapi/properties.yml), but
    # dev__raw is still needed as the destination schema for dbt seeds
    # (+schema: raw in dbt_project.yml) — without it, models that ref a
    # seed via {{ ref('seeds__*') }} fail with "Database dev__raw does
    # not exist". Source-tier models clamp event_date to the previous
    # calendar month under target.name=='dev' (see
    # dbt/macros/incremental_clause.sql). The `fortune-dev` Lightdash
    # project's warehouse points here.
    "dev",
    "dev__sources",
    "dev__calculations",
    "dev__mart",
    "dev__elementary",
  ]
}

resource "clickhousedbops_database" "dbt" {
  for_each = toset(local.dbt_databases)
  name     = each.key
}

resource "clickhousedbops_user" "scrapy" {
  name                 = data.vault_kv_secret_v2.clickhouse.data["scrapy-username"]
  password_sha256_hash = sha256(data.vault_kv_secret_v2.clickhouse.data["scrapy-password"])
}

resource "clickhousedbops_user" "dbt" {
  name                 = data.vault_kv_secret_v2.clickhouse.data["dbt-username"]
  password_sha256_hash = sha256(data.vault_kv_secret_v2.clickhouse.data["dbt-password"])
}

# clickhousedbops issues one resource per privilege. CREATE and DROP must be
# spelled with the granular per-object suffixes (TABLE / VIEW / DICTIONARY)
# because ClickHouse stores grants in expanded form in system.grants and the
# provider's read-back times out (30s) trying to find an exact "CREATE" or
# "DROP" row. SELECT/INSERT/ALTER/TRUNCATE/OPTIMIZE round-trip cleanly.
locals {
  db_privileges = [
    "SELECT",
    "INSERT",
    "ALTER",
    "CREATE TABLE",
    "CREATE VIEW",
    "CREATE DICTIONARY",
    "DROP TABLE",
    "DROP VIEW",
    "DROP DICTIONARY",
    "TRUNCATE",
    "OPTIMIZE",
  ]
}

resource "clickhousedbops_grant_privilege" "scrapy_prod_raw" {
  for_each          = toset(local.db_privileges)
  privilege_name    = each.key
  grantee_user_name = clickhousedbops_user.scrapy.name
  database_name     = clickhousedbops_database.prod_raw.name
}

resource "clickhousedbops_grant_privilege" "dbt_prod_raw" {
  for_each          = toset(local.db_privileges)
  privilege_name    = each.key
  grantee_user_name = clickhousedbops_user.dbt.name
  database_name     = clickhousedbops_database.prod_raw.name
}

# Same on dev__raw so dbt --target dev (sandbox) still has write access if a
# developer chooses to populate it. Scrapy keeps a grant here so an operator
# can flip CLICKHOUSE_DATABASE back to dev__raw for an isolated dry-run
# without re-applying tofu.
resource "clickhousedbops_grant_privilege" "scrapy_dev_raw" {
  for_each          = toset(local.db_privileges)
  privilege_name    = each.key
  grantee_user_name = clickhousedbops_user.scrapy.name
  database_name     = clickhousedbops_database.dev_raw.name
}

resource "clickhousedbops_grant_privilege" "dbt_dev_raw" {
  for_each          = toset(local.db_privileges)
  privilege_name    = each.key
  grantee_user_name = clickhousedbops_user.dbt.name
  database_name     = clickhousedbops_database.dev_raw.name
}

# Same 11 privileges on each per-layer schema dbt materializes into. Use a
# Cartesian product so each (privilege × database) pair becomes one
# clickhousedbops_grant_privilege resource — that's the granularity the
# provider's read-back expects (see comment on db_privileges above).
resource "clickhousedbops_grant_privilege" "dbt" {
  for_each = {
    for pair in setproduct(local.dbt_databases, local.db_privileges) :
    "${pair[0]}/${pair[1]}" => { database = pair[0], privilege = pair[1] }
  }
  privilege_name    = each.value.privilege
  grantee_user_name = clickhousedbops_user.dbt.name
  database_name     = clickhousedbops_database.dbt[each.value.database].name
}

# ClickHouse 24.x+ requires an explicit grant to read INFORMATION_SCHEMA.
# dbt's adapter queries INFORMATION_SCHEMA.COLUMNS during relation
# introspection. Without this it fails with Code: 497 "Not enough privileges
# ... ON INFORMATION_SCHEMA.COLUMNS". Grant scrapy the same access for
# parity (clickhouse-connect's introspection paths can hit it too).
resource "clickhousedbops_grant_privilege" "scrapy_information_schema" {
  privilege_name    = "SELECT"
  grantee_user_name = clickhousedbops_user.scrapy.name
  database_name     = "INFORMATION_SCHEMA"
}

resource "clickhousedbops_grant_privilege" "dbt_information_schema" {
  privilege_name    = "SELECT"
  grantee_user_name = clickhousedbops_user.dbt.name
  database_name     = "INFORMATION_SCHEMA"
}
