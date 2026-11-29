# Adopt ClickHouse databases that already exist out-of-band into Terraform
# state. A prior apply left the state truncated (users + the two *__elementary
# databases + the INFORMATION_SCHEMA grants survived; everything else was lost),
# so each subsequent apply hit the first already-present database — prod__raw —
# and aborted with DATABASE_ALREADY_EXISTS before it could (re)create the grants.
#
# These databases exist regardless of Terraform: dbt issues
# `CREATE DATABASE IF NOT EXISTS` for every target schema, and Scrapy lands raw
# data in prod__raw. The clickhousedbops_database resource imports by name on a
# single-node CHI (no `cluster:` prefix needed). clickhousedbops_grant_privilege
# is not importable, but ClickHouse GRANT is idempotent, so once the databases
# are in state the same apply recreates all the grants harmlessly.
#
# dev__elementary and prod__elementary are intentionally absent — they already
# survived in state. These blocks are no-ops once the import has happened and can
# be removed in a follow-up commit.

import {
  to = clickhousedbops_database.prod_raw
  id = "prod__raw"
}

import {
  to = clickhousedbops_database.dev_raw
  id = "dev__raw"
}

import {
  to = clickhousedbops_database.dbt["prod"]
  id = "prod"
}

import {
  to = clickhousedbops_database.dbt["prod__sources"]
  id = "prod__sources"
}

import {
  to = clickhousedbops_database.dbt["prod__calculations"]
  id = "prod__calculations"
}

import {
  to = clickhousedbops_database.dbt["prod__mart"]
  id = "prod__mart"
}

import {
  to = clickhousedbops_database.dbt["dev"]
  id = "dev"
}

import {
  to = clickhousedbops_database.dbt["dev__sources"]
  id = "dev__sources"
}

import {
  to = clickhousedbops_database.dbt["dev__calculations"]
  id = "dev__calculations"
}

import {
  to = clickhousedbops_database.dbt["dev__mart"]
  id = "dev__mart"
}
