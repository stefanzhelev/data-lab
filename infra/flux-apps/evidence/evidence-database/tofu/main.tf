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
    forgejo = {
      source  = "svalabs/forgejo"
      version = "~> 1.4"
    }
  }
  backend "kubernetes" {
    secret_suffix = "evidence-database"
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

# Admin creds are written by flux-apps/clickhouse/clickhouse-vault-secrets;
# the evidence user's own password is written by
# flux-apps/evidence/evidence-vault-secrets (depends_on in terraform.yaml).
data "vault_kv_secret_v2" "clickhouse" {
  mount = "secret"
  name  = "clickhouse"
}

data "vault_kv_secret_v2" "evidence" {
  mount = "secret"
  name  = "evidence"
}

data "vault_kv_secret_v2" "forgejo" {
  mount = "secret"
  name  = "forgejo"
}

provider "clickhousedbops" {
  host     = "clickhouse-clickhouse.clickhouse.svc.cluster.local"
  port     = 8123
  protocol = "http"
  auth_config = {
    strategy = "basicauth"
    username = data.vault_kv_secret_v2.clickhouse.data["admin-username"]
    password = data.vault_kv_secret_v2.clickhouse.data["admin-password"]
  }
}

provider "forgejo" {
  host     = "http://forgejo-http.forgejo.svc.cluster.local:3000"
  username = data.vault_kv_secret_v2.forgejo.data["admin-username"]
  password = data.vault_kv_secret_v2.forgejo.data["admin-password"]
}

# Read-only user for the evidence.dev build job. The job runs `evidence
# sources` against prod__mart at build time and bakes the results into the
# static site, so the user only needs SELECT on prod__mart. Password is
# sha256-hashed at apply time; plaintext lives only in Vault.
resource "clickhousedbops_user" "evidence" {
  name                 = data.vault_kv_secret_v2.evidence.data["clickhouse-username"]
  password_sha256_hash = sha256(data.vault_kv_secret_v2.evidence.data["clickhouse-password"])
}

resource "clickhousedbops_grant_privilege" "evidence_select_mart" {
  privilege_name    = "SELECT"
  grantee_user_name = clickhousedbops_user.evidence.name
  database_name     = "prod__mart"
}

# The Evidence ClickHouse adapter (clickhouse-js underneath) reads
# `EVIDENCE_SOURCE__clickhouse__user` / `EVIDENCE_SOURCE__clickhouse__password`
# at build time. These are surfaced to .forgejo/workflows/evidence-build.yml
# via repo-scoped Actions secrets so the workflow can pass them as env vars.
# The Forgejo `fortune` repo is owned by data-workflows-docker-registry; we
# only attach more secrets to it here.
data "forgejo_repository" "fortune" {
  owner = "platform-admin"
  name  = "fortune"
}

resource "forgejo_repository_action_secret" "clickhouse_username" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "EVIDENCE_CLICKHOUSE_USERNAME"
  data          = data.vault_kv_secret_v2.evidence.data["clickhouse-username"]
}

resource "forgejo_repository_action_secret" "clickhouse_password" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "EVIDENCE_CLICKHOUSE_PASSWORD"
  data          = data.vault_kv_secret_v2.evidence.data["clickhouse-password"]
}
