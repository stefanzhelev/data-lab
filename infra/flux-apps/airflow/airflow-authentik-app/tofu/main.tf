terraform {
  required_version = ">= 1.0"
  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = ">= 2024.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-airflow"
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

# Airflow uses its own local admin account (no OIDC wired up) — this is a
# launch-only dashboard entry. Sign in with the admin creds rendered into
# the airflow-webserver-credentials Secret by the vault-secrets terraform.
resource "authentik_application" "airflow" {
  name            = "Airflow"
  slug            = "airflow"
  meta_launch_url = "https://airflow.internal.example.com"
  meta_icon       = "https://assets.example.com/logos/airflow/airflow_128x128.png"
  open_in_new_tab = true
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users.
# Gate it behind a per-app group so access must be granted explicitly (add a
# user to "app-airflow"). The "admins" group keeps blanket access for operators.
# policy_engine_mode defaults to "any", so membership in EITHER group grants access.
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-airflow"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.airflow.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.airflow.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}
