terraform {
  required_version = ">= 1.0"
  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = ">= 2024.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-marimohub"
    namespace     = "flux-system"
  }
}

variable "vault_token" {
  type      = string
  sensitive = true
}

variable "authentik_token" {
  type      = string
  sensitive = true
}

provider "vault" {
  address = "http://vault.vault.svc.cluster.local:8200"
  token   = var.vault_token
}

provider "authentik" {
  url   = "https://auth.example.com"
  token = var.authentik_token
}

# ---------- data sources ----------

data "authentik_flow" "default_authorization" {
  slug = "default-provider-authorization-implicit-consent"
}

data "authentik_flow" "default_invalidation" {
  slug = "default-provider-invalidation-flow"
}

data "vault_kv_secret_v2" "signing_key" {
  mount = "secret"
  name  = "authentik-signing-key"
}

data "authentik_property_mapping_provider_scope" "openid" {
  managed = "goauthentik.io/providers/oauth2/scope-openid"
}

# The managed profile scope also emits the `groups` claim (group names),
# which MarimoHub reads via MARIMOHUB_AUTH_OIDC_GROUPS_CLAIM=/groups.
data "authentik_property_mapping_provider_scope" "profile" {
  managed = "goauthentik.io/providers/oauth2/scope-profile"
}

# MarimoHub requires `email_verified: true` by default
# (MARIMOHUB_AUTH_OIDC_EMAIL_VERIFICATION=required). Authentik's managed email
# scope omits the claim, so pin it — Authentik accounts are admin-managed.
resource "authentik_property_mapping_provider_scope" "marimohub_email" {
  name       = "MarimoHub email (email_verified=true)"
  scope_name = "email"
  expression = <<-EOT
    return {
        "email": request.user.email,
        "email_verified": True,
    }
  EOT
}

# ---------- OAuth2 provider (confidential client for MarimoHub) ----------

resource "authentik_provider_oauth2" "marimohub" {
  name               = "MarimoHub"
  client_type        = "confidential"
  client_id          = "marimohub"
  authorization_flow = data.authentik_flow.default_authorization.id
  invalidation_flow  = data.authentik_flow.default_invalidation.id
  signing_key        = data.vault_kv_secret_v2.signing_key.data["id"]

  # MarimoHub's callback is fixed at /api/auth/callback.
  # Strict URIs only (Authentik CORS ignores regex patterns).
  allowed_redirect_uris = [
    { matching_mode = "strict", url = "https://marimohub.internal.example.com/api/auth/callback" },
  ]

  property_mappings = [
    data.authentik_property_mapping_provider_scope.openid.id,
    authentik_property_mapping_provider_scope.marimohub_email.id,
    data.authentik_property_mapping_provider_scope.profile.id,
  ]

  # MarimoHub keys users on `sub` within the issuer — keep it stable.
  sub_mode                   = "user_uuid"
  include_claims_in_id_token = true
}

# ---------- Application ----------

resource "authentik_application" "marimohub" {
  name              = "MarimoHub"
  slug              = "marimohub"
  protocol_provider = authentik_provider_oauth2.marimohub.id
  meta_launch_url   = "https://marimohub.internal.example.com"
  open_in_new_tab   = true
}

# ---------- Store credentials in Vault ----------

resource "vault_kv_secret_v2" "marimohub_oidc" {
  mount = "secret"
  name  = "marimohub-oidc"
  data_json = jsonencode({
    "client-id"     = authentik_provider_oauth2.marimohub.client_id
    "client-secret" = authentik_provider_oauth2.marimohub.client_secret
  })
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users.
# Gate it behind a per-app group (add users to "app-marimohub"); "admins"
# keeps blanket access. policy_engine_mode "any": either group grants access.
# This binding is the ONLY login gate — MarimoHub has no group vars (1h session cap).
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-marimohub"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.marimohub.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.marimohub.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}

# ---------- Break-glass MarimoHub super admin ----------
# MarimoHub has no local password login (OIDC only), so its "admin account" is
# a dedicated Authentik user named in MARIMOHUB_SUPER_ADMINS by email
# (marimohub-config/helmrelease.yaml). Sign in as it to promote Authentik users
# inside MarimoHub. Credentials at secret/marimohub-admin. Rotating the password
# here rotates it in Authentik; the email must stay in lock-step with the
# HelmRelease.
resource "random_password" "admin" {
  length  = 32
  special = false
}

resource "authentik_user" "admin" {
  username  = "marimohub-admin"
  name      = "MarimoHub admin"
  email     = "marimohub-admin@example.com"
  type      = "internal"
  is_active = true
  password  = random_password.admin.result
  groups    = [authentik_group.app_access.id]
}

resource "vault_kv_secret_v2" "marimohub_admin" {
  mount = "secret"
  name  = "marimohub-admin"
  data_json = jsonencode({
    "username" = authentik_user.admin.username
    "password" = random_password.admin.result
    "email"    = authentik_user.admin.email
  })
}
