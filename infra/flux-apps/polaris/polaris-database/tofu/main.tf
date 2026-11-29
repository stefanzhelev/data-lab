terraform {
  required_version = ">= 1.0"

  required_providers {
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.0"
    }
  }

  backend "kubernetes" {
    secret_suffix = "polaris-database"
    namespace     = "flux-system"
  }
}

variable "pg_host" {
  type = string
}

variable "pg_port" {
  type    = string
  default = "5432"
}

variable "pg_superuser_password" {
  type      = string
  sensitive = true
}

variable "db_name" {
  type = string
}

variable "db_user" {
  type = string
}

variable "db_password" {
  type      = string
  sensitive = true
}

provider "postgresql" {
  host     = var.pg_host
  port     = var.pg_port
  username = "postgres"
  password = var.pg_superuser_password
  sslmode  = "require"
}

resource "postgresql_role" "app" {
  name     = var.db_user
  login    = true
  password = var.db_password
}

resource "postgresql_database" "app" {
  name  = var.db_name
  owner = postgresql_role.app.name
}

# Polaris' relational-jdbc backend connects with currentSchema=POLARIS_SCHEMA
# (chart + admin-tool default, passed unquoted → folds to polaris_schema) and
# expects that schema to already exist; the bootstrap Job then creates the
# tables inside it. Owned by the polaris role so it can run the DDL.
resource "postgresql_schema" "polaris" {
  name     = "polaris_schema"
  database = postgresql_database.app.name
  owner    = postgresql_role.app.name
}
