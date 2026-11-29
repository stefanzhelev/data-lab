terraform {
  required_version = ">= 1.0"
  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = ">= 2024.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-dagster"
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

# ---------- data sources ----------

data "authentik_flow" "default_authorization" {
  slug = "default-provider-authorization-implicit-consent"
}

data "authentik_flow" "default_invalidation" {
  slug = "default-provider-invalidation-flow"
}

# Auto-created "Local Kubernetes Cluster" integration that ships with an
# in-cluster Authentik install. Assigning it to the outpost below lets
# Authentik's integrated controller deploy the proxy outpost Deployment +
# Service (ak-outpost-dagster-proxy) into the authentik namespace itself.
data "authentik_service_connection_kubernetes" "local" {
  name = "Local Kubernetes Cluster"
}

# ---------- Proxy provider (forward-auth, single application) ----------

# Dagster OSS has no built-in login, so we front it with an Authentik proxy
# provider in forward_single mode. The Traefik forward-auth middleware
# (flux-apps/dagster/dagster-config/forward-auth-middleware.yaml) calls this
# provider's outpost on every request and redirects unauthenticated users
# into the Authentik auth flow.
resource "authentik_provider_proxy" "dagster" {
  name               = "Dagster"
  external_host      = "https://dagster.internal.example.com"
  mode               = "forward_single"
  authorization_flow = data.authentik_flow.default_authorization.id
  invalidation_flow  = data.authentik_flow.default_invalidation.id
}

# ---------- Application ----------

resource "authentik_application" "dagster" {
  name              = "Dagster"
  slug              = "dagster"
  protocol_provider = authentik_provider_proxy.dagster.id
  meta_launch_url   = "https://dagster.internal.example.com"
  meta_icon         = "https://assets.example.com/logos/dagster/dagster_128x128.png"
  open_in_new_tab   = true
}

# ---------- Dedicated proxy outpost ----------

# A standalone proxy outpost (rather than reusing the embedded one) keeps this
# module fully create-only — tofu-controller can't run an interactive
# `tofu import`, which managing the pre-existing embedded outpost would
# require. The integrated Kubernetes controller deploys it as
# ak-outpost-dagster-proxy in the authentik namespace; the Dagster ingress and
# forward-auth middleware reference that Service name.
resource "authentik_outpost" "dagster" {
  name               = "dagster-proxy"
  type               = "proxy"
  protocol_providers = [authentik_provider_proxy.dagster.id]
  service_connection = data.authentik_service_connection_kubernetes.local.id
  config = jsonencode({
    authentik_host          = "https://auth.example.com"
    authentik_host_insecure = false
    log_level               = "info"
    kubernetes_replicas     = 1
    kubernetes_namespace    = "authentik"
    object_naming_template  = "ak-outpost-%(name)s"
    # The integrated controller also creates an Ingress for the
    # /outpost.goauthentik.io/ auth-handshake paths on the external_host. It
    # must match this cluster's conventions: the internalsecure entrypoint
    # (VPN-only, same as the Dagster UI ingress) and a cert-manager-issued
    # cert, otherwise Traefik serves it on the wrong entrypoint with a missing
    # TLS secret and the login redirect 404s.
    kubernetes_ingress_secret_name = "dagster-outpost-tls"
    kubernetes_ingress_annotations = {
      "cert-manager.io/cluster-issuer"                   = "letsencrypt-prod"
      "traefik.ingress.kubernetes.io/router.entrypoints" = "internalsecure"
    }
  })
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users.
# Gate it behind a per-app group so access must be granted explicitly (add a
# user to "app-dagster"). The "admins" group keeps blanket access for operators.
# policy_engine_mode defaults to "any", so membership in EITHER group grants access.
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-dagster"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.dagster.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.dagster.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}
