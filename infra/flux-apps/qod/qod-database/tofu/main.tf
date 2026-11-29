terraform {
  required_version = ">= 1.0"

  required_providers {
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.0"
    }
  }

  backend "kubernetes" {
    secret_suffix = "qod-database"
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

# Dedicated NON-superuser role, per the chart's guidance: every node pod holds
# QOD's login to attach catalogs on QOD's own server, so a superuser login would
# hand node SQL users the whole Postgres server. CREATEDB lets QOD create the
# per-tenant catalog databases (`<tenant>_<db>`) it manages itself; the
# `fortune_lake` catalog is NOT one of them — it is owned by the ducklake role
# (ducklake-database) and QOD attaches it with that role's own login.
resource "postgresql_role" "app" {
  name            = var.db_user
  login           = true
  create_database = true
  password        = var.db_password
}

resource "postgresql_database" "app" {
  name  = var.db_name
  owner = postgresql_role.app.name
}

# QOD_PG_SCHEMA (chart default `main`) holds the qodstate_* control-plane tables.
resource "postgresql_schema" "main" {
  name     = "main"
  database = postgresql_database.app.name
  owner    = postgresql_role.app.name
}
