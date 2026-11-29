terraform {
  required_version = ">= 1.0"
  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = ">= 2024.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-clickhouse-restore"
    namespace     = "flux-system"
  }
}

variable "authentik_token" {
  type      = string
  sensitive = true
}

provider "authentik" {
  url   = "https://auth.example.com"
  token = var.authentik_token
}

# Link-only dashboard tile to the clickhouse-restore standby's play UI. Same
# native-auth model as the main instance (the play UI prompts for credentials).
resource "authentik_application" "clickhouse_restore" {
  name            = "CH Restore"
  slug            = "clickhouse-restore"
  meta_launch_url = "https://clickhouse-restore.internal.example.com/play"
  meta_icon       = "https://assets.example.com/logos/clickhouse/clickhouse_128x128.png"
  open_in_new_tab = true
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users.
# Gate it behind a per-app group so access must be granted explicitly (add a
# user to "app-clickhouse-restore"). The "admins" group keeps blanket access for operators.
# policy_engine_mode defaults to "any", so membership in EITHER group grants access.
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-clickhouse-restore"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.clickhouse_restore.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.clickhouse_restore.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}
