terraform {
  required_version = ">= 1.0"
  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = ">= 2024.0"
    }
  }
  backend "kubernetes" {
    secret_suffix = "authentik-app-temporal"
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

data "authentik_service_connection_kubernetes" "local" {
  name = "Local Kubernetes Cluster"
}

# ---------- Proxy provider (forward-auth, single application) ----------

# 🚨 THE TEMPORAL WEB UI HAS NO LOGIN OF ITS OWN. It is a read/write console over
# every workflow in the cluster — inputs, payloads, and the ability to terminate a
# run — and the chart ships it with no authentication whatsoever. helmrelease.yaml
# left it unexposed for exactly that reason; this module is what makes exposing it
# defensible rather than a decision reversed in silence.
#
# 🚨 THIS GATES THE UI ONLY, NOT THE gRPC FRONTEND. The two share a hostname and the
# IngressRoute splits them by path — see temporal-config/ingressroute.yaml. A gRPC
# client cannot follow an HTML login redirect, so putting this middleware on the
# frontend route would break every worker and the trading app with them.
resource "authentik_provider_proxy" "temporal" {
  name               = "Temporal"
  external_host      = "https://temporal.internal.example.com"
  mode               = "forward_single"
  authorization_flow = data.authentik_flow.default_authorization.id
  invalidation_flow  = data.authentik_flow.default_invalidation.id
}

# ---------- Application (homepage tile) ----------

resource "authentik_application" "temporal" {
  name              = "Temporal"
  slug              = "temporal"
  protocol_provider = authentik_provider_proxy.temporal.id
  meta_launch_url   = "https://temporal.internal.example.com"
  meta_description  = "Workflow history for backtest runs — what a run did, and why it failed."
  # Served by the assets gallery in pages/assets. Only src/logos/temporal.png is
  # committed — public/logos/ is gitignored and generate-logos.mjs fans out the sizes
  # at build time, so this URL exists once Cloudflare Pages has built the site.
  meta_icon       = "https://assets.example.com/logos/temporal/temporal_128x128.png"
  open_in_new_tab = true
}

# ---------- Dedicated proxy outpost ----------

# Standalone rather than the embedded outpost, so this module stays create-only:
# tofu-controller cannot run an interactive `tofu import`. The integrated Kubernetes
# controller deploys it as ak-outpost-temporal-proxy in the authentik namespace, which
# is the Service name the Middleware in temporal-config/ingressroute.yaml dials.
#
# 🚨 The controller also creates its own Ingress for the /outpost.goauthentik.io/
# handshake paths on external_host, and it MUST land on internalsecure with a
# cert-manager cert or the login redirect 404s on a host that is otherwise healthy.
# Traefik prefers that Ingress over the UI route because its rule is longer — the same
# mechanism the trading app's ingress already relies on, which is also why the UI
# route must not be given an explicit priority.
resource "authentik_outpost" "temporal" {
  name               = "temporal-proxy"
  type               = "proxy"
  protocol_providers = [authentik_provider_proxy.temporal.id]
  service_connection = data.authentik_service_connection_kubernetes.local.id
  config = jsonencode({
    authentik_host                 = "https://auth.example.com"
    authentik_host_insecure        = false
    log_level                      = "info"
    kubernetes_replicas            = 1
    kubernetes_namespace           = "authentik"
    object_naming_template         = "ak-outpost-%(name)s"
    kubernetes_ingress_secret_name = "temporal-outpost-tls"
    kubernetes_ingress_annotations = {
      "cert-manager.io/cluster-issuer"                   = "letsencrypt-prod"
      "traefik.ingress.kubernetes.io/router.entrypoints" = "internalsecure"
    }
  })
}

# ---------- Deny-by-default app access ----------
# An application with no policy bindings is open to ALL authenticated users. Gate it
# behind a per-app group so access is granted explicitly (add a user to
# "app-temporal"); "admins" keeps blanket access for operators. policy_engine_mode
# defaults to "any", so membership in EITHER group grants access.
data "authentik_group" "access_admins" {
  name = "admins"
}

resource "authentik_group" "app_access" {
  name = "app-temporal"
}

resource "authentik_policy_binding" "access_app_group" {
  target = authentik_application.temporal.uuid
  group  = authentik_group.app_access.id
  order  = 0
}

resource "authentik_policy_binding" "access_admins" {
  target = authentik_application.temporal.uuid
  group  = data.authentik_group.access_admins.id
  order  = 10
}
