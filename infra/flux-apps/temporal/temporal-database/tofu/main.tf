terraform {
  required_version = ">= 1.0"

  required_providers {
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.0"
    }
  }

  backend "kubernetes" {
    secret_suffix = "temporal-database"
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

variable "db_user" {
  type = string
}

variable "db_password" {
  type      = string
  sensitive = true
}

variable "db_name" {
  type = string
}

variable "visibility_db_name" {
  type = string
}

provider "postgresql" {
  host     = var.pg_host
  port     = var.pg_port
  username = "postgres"
  password = var.pg_superuser_password
  sslmode  = "require"
}

resource "postgresql_role" "temporal" {
  name     = var.db_user
  login    = true
  password = var.db_password
}

# 🚨 TWO DATABASES, NOT TWO SCHEMAS. Temporal's visibility store is a separate
# database with its own schema version, migrated by its own temporal-sql-tool run.
# Pointing both stores at one database appears to work until the two schema
# migrations collide on identically-named tables.
resource "postgresql_database" "temporal" {
  name  = var.db_name
  owner = postgresql_role.temporal.name
}

resource "postgresql_database" "visibility" {
  name  = var.visibility_db_name
  owner = postgresql_role.temporal.name
}

# 🚨 THE CHART'S OWN create-database STEP IS DISABLED because these exist. Both are
# created here so the role owns them from the start; `temporal-sql-tool
# create-database` would need CREATEDB on the role, which is a privilege the server
# has no other use for and would keep for the life of the deployment.
