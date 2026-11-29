terraform {
  required_version = ">= 1.0"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 4.0"
    }
    harbor = {
      source  = "goharbor/harbor"
      version = "~> 3.11"
    }
    forgejo = {
      source  = "svalabs/forgejo"
      version = "~> 1.4"
    }
  }
  backend "kubernetes" {
    secret_suffix = "data-workflows-docker-registry"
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

# Harbor admin password — written by flux-apps/harbor/harbor-vault-secrets.
data "vault_kv_secret_v2" "harbor" {
  mount = "secret"
  name  = "harbor"
}

# Forgejo admin creds — written by flux-apps/forgejo/forgejo-vault-secrets.
# Used both to create the data-lab repo and to seed repo-scoped Actions
# secrets (HARBOR_USERNAME/HARBOR_TOKEN) from the push robot below.
data "vault_kv_secret_v2" "forgejo" {
  mount = "secret"
  name  = "forgejo"
}

provider "forgejo" {
  host     = "http://forgejo-http.forgejo.svc.cluster.local:3000"
  username = data.vault_kv_secret_v2.forgejo.data["admin-username"]
  password = data.vault_kv_secret_v2.forgejo.data["admin-password"]
}

# In-cluster URL avoids depending on external DNS / cert-manager during
# reconciliation. The provider appends `/api/v2.0` itself — do not include it.
# External image pulls from pods still use harbor.internal.example.com —
# that host goes into the dockerconfigjson `server` field below.
provider "harbor" {
  url      = "http://harbor-core.harbor.svc.cluster.local"
  username = "admin"
  password = data.vault_kv_secret_v2.harbor.data["admin-password"]
  insecure = true
}

resource "harbor_project" "data_workflows" {
  name = "data-workflows"
}

# Project-scoped robot, pull-only. `duration = -1` disables expiration so the
# image-pull Secret doesn't suddenly stop authenticating after 30 days.
resource "harbor_robot_account" "pull" {
  name        = "pull"
  description = "Image-pull robot for the data-workflows namespace"
  level       = "project"
  duration    = -1
  permissions {
    kind      = "project"
    namespace = harbor_project.data_workflows.name
    access {
      action   = "pull"
      resource = "repository"
    }
  }
}

# Secret is captured on create (Sensitive, persisted in the Kubernetes-backed
# tfstate). Consumed by
# flux-apps/data-workflows/data-workflows-external-secrets/external-secret-docker-registry.yaml
# which renders it into a dockerconfigjson for imagePullSecrets. `server` is
# the host that pod image references use (kubelet resolves that host, not the
# cluster-internal harbor-core Service).
resource "vault_kv_secret_v2" "docker_registry" {
  mount = "secret"
  name  = "data-workflows-docker-registry"

  data_json = jsonencode({
    "server"   = "harbor.internal.example.com"
    "username" = harbor_robot_account.pull.full_name
    "token"    = harbor_robot_account.pull.secret
    "email"    = "k8s@example.com"
  })
}

# Push robot used only by the Forgejo Actions workflow (.forgejo/workflows/
# dlt-build.yml) to push built images. Kept separate from the pull robot so
# Airflow pods, which only need to pull, never hold push credentials.
resource "harbor_robot_account" "push" {
  name        = "push"
  description = "Image-push robot used by the Forgejo Actions dlt-build workflow"
  level       = "project"
  duration    = -1
  permissions {
    kind      = "project"
    namespace = harbor_project.data_workflows.name
    access {
      action   = "push"
      resource = "repository"
    }
    access {
      action   = "pull"
      resource = "repository"
    }
  }
}

# The Forgejo-side copy of the repo. Named `fortune` (shorter than GitHub's
# `data-lab`) because on Forgejo it only exists to host CI workflows;
# GitHub remains the source of truth that Flux pulls from. Owned by this
# module because the only reason the repo exists on Forgejo is to fire
# Forgejo Actions — if more workflows or repos start living on Forgejo,
# split this out into a dedicated flux-apps/forgejo/forgejo-repos module.
#
# Owned by the dev's personal Forgejo user (auto-provisioned on first OIDC
# login via Authentik — see flux-apps/forgejo/forgejo-init's configure_oauth)
# rather than forgejo-admin, so the repo lives where the dev naturally works
# and PRs/issues are attributable. The provider is authenticated as admin
# (via secret/forgejo) and uses the admin create-repo-for-user API path.
#
# `auto_init = false` keeps the repo empty — the dev machine populates it
# via a second `git push` origin. `has_actions = true` ensures Actions is
# enabled on the repo (Forgejo defaults to off at the repo level even if
# enabled globally).
resource "forgejo_repository" "fortune" {
  owner       = "platform-admin"
  name        = "fortune"
  description = "Forgejo-side copy of github.com/example-org/data-lab. Exists to fire Forgejo Actions workflows; dev pushes to both origins."
  private     = true
  auto_init   = false
  has_actions = true
}

# Repo-scoped Actions secrets — the Harbor push-robot username + token.
# Referenced as ${{ secrets.HARBOR_USERNAME }} / ${{ secrets.HARBOR_TOKEN }}
# in .forgejo/workflows/dlt-build.yml.
resource "forgejo_repository_action_secret" "harbor_username" {
  repository_id = forgejo_repository.fortune.id
  name          = "HARBOR_USERNAME"
  data          = harbor_robot_account.push.full_name
}

resource "forgejo_repository_action_secret" "harbor_token" {
  repository_id = forgejo_repository.fortune.id
  name          = "HARBOR_TOKEN"
  data          = harbor_robot_account.push.secret
}
