terraform {
  required_version = ">= 1.0"
  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = ">= 2024.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-dbt-docs"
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

# dbt docs is a static, build-time-rendered HTML site with no native auth —
# launch-only dashboard entry; the nginx pod just serves the HTML produced
# by the dbt_docs Airflow DAG via the shared NFS mount.
resource "authentik_application" "dbt_docs" {
  name            = "dbt docs"
  slug            = "dbt-docs"
  meta_launch_url = "https://dbt.internal.example.com"
  meta_icon       = "https://assets.example.com/logos/dbt/dbt_128x128.png"
  open_in_new_tab = true
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users.
# Gate it behind a per-app group so access must be granted explicitly (add a
# user to "app-dbt-docs"). The "admins" group keeps blanket access for operators.
# policy_engine_mode defaults to "any", so membership in EITHER group grants access.
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-dbt-docs"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.dbt_docs.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.dbt_docs.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}
