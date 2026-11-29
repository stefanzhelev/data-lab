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
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-lightdash"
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

data "authentik_property_mapping_provider_scope" "email" {
  managed = "goauthentik.io/providers/oauth2/scope-email"
}

data "authentik_property_mapping_provider_scope" "profile" {
  managed = "goauthentik.io/providers/oauth2/scope-profile"
}

# ---------- OAuth2 provider (confidential client for Lightdash SSO) ----------

resource "authentik_provider_oauth2" "lightdash" {
  name               = "Lightdash"
  client_type        = "confidential"
  client_id          = "lightdash"
  authorization_flow = data.authentik_flow.default_authorization.id
  invalidation_flow  = data.authentik_flow.default_invalidation.id
  signing_key        = data.vault_kv_secret_v2.signing_key.data["id"]

  # Lightdash's (undocumented) generic OIDC connector (AUTH_OIDC_*) renders a
  # "Sign in with OpenID Connect" button rather than the Okta-branded one we
  # got from AUTH_OKTA_*. Callback is fixed at /api/v1/oauth/redirect/oidc.
  # Strict URIs only — Authentik CORS ignores regex patterns.
  allowed_redirect_uris = [
    { matching_mode = "strict", url = "https://lightdash.internal.example.com/api/v1/oauth/redirect/oidc" },
  ]

  property_mappings = [
    data.authentik_property_mapping_provider_scope.openid.id,
    data.authentik_property_mapping_provider_scope.email.id,
    data.authentik_property_mapping_provider_scope.profile.id,
  ]

  sub_mode                   = "user_uuid"
  include_claims_in_id_token = true
}

# ---------- Application ----------

resource "authentik_application" "lightdash" {
  name              = "Lightdash"
  slug              = "lightdash"
  protocol_provider = authentik_provider_oauth2.lightdash.id
  # Hit the OIDC login endpoint directly so dashboard clicks skip Lightdash's
  # /register marketing page and go straight into the SSO redirect.
  meta_launch_url = "https://lightdash.internal.example.com/api/v1/login/oidc"
  meta_icon       = "https://assets.example.com/logos/lightdash/lightdash_128x128.png"
  open_in_new_tab = true
}

# ---------- Store credentials in Vault ----------

resource "vault_kv_secret_v2" "lightdash_oidc" {
  mount = "secret"
  name  = "lightdash-oidc"
  data_json = jsonencode({
    "client-id"     = authentik_provider_oauth2.lightdash.client_id
    "client-secret" = authentik_provider_oauth2.lightdash.client_secret
  })
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users.
# Gate it behind a per-app group so access must be granted explicitly (add a
# user to "app-lightdash"). The "admins" group keeps blanket access for operators.
# policy_engine_mode defaults to "any", so membership in EITHER group grants access.
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-lightdash"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.lightdash.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.lightdash.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}
