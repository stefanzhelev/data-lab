terraform {
  required_version = ">= 1.0"

  required_providers {
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.0"
    }
  }

  backend "kubernetes" {
    secret_suffix = "ducklake-database"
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

# The DuckLake catalog (ducklake_* tables) lives in the database's `public`
# schema, which the owning role controls (pg_database_owner), and DuckLake
# creates the tables itself on first ATTACH. No METADATA_SCHEMA: QOD's nodes
# can't pass one, so any other schema would split the lake into two catalogs.

# The schema in the original `ducklake` database (renamed to fortune_lake for
# QOD) was created without drop_cascade, so destroying it failed on its
# ducklake_* tables. Forget it instead: replacing the database drops it along
# with everything inside.
removed {
  from = postgresql_schema.ducklake
  lifecycle {
    destroy = false
  }
}
