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
    secret_suffix = "dagster-docker-registry"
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

# Forgejo admin creds — used to seed repo-scoped Actions secrets for the
# dagster push robot on the existing fortune repo (the repo itself is created
# by flux-apps/data-workflows/data-workflows-docker-registry/tofu).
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
# reconciliation. Pods still pull images via harbor.internal.example.com
# (kubelet does that DNS lookup, not the cluster-internal harbor-core Service).
provider "harbor" {
  url      = "http://harbor-core.harbor.svc.cluster.local"
  username = "admin"
  password = data.vault_kv_secret_v2.harbor.data["admin-password"]
  insecure = true
}

# Dedicated Harbor project keeps the dagster user-code image separate from the
# other pipelines so quotas / robot scopes can evolve independently.
resource "harbor_project" "dagster" {
  name = "dagster"
}

# Project-scoped pull-only robot. `duration = -1` disables expiration so the
# image-pull Secret in the dagster namespace doesn't suddenly stop
# authenticating after 30 days.
resource "harbor_robot_account" "pull" {
  name        = "pull"
  description = "Image-pull robot for the dagster namespace"
  level       = "project"
  duration    = -1
  permissions {
    kind      = "project"
    namespace = harbor_project.dagster.name
    access {
      action   = "pull"
      resource = "repository"
    }
  }
}

# Consumed by
# flux-apps/dagster/dagster-external-secrets/external-secret-docker-registry.yaml
# which renders it into a dockerconfigjson for imagePullSecrets.
resource "vault_kv_secret_v2" "docker_registry" {
  mount = "secret"
  name  = "dagster-docker-registry"

  data_json = jsonencode({
    "server"   = "harbor.internal.example.com"
    "username" = harbor_robot_account.pull.full_name
    "token"    = harbor_robot_account.pull.secret
    "email"    = "k8s@example.com"
  })
}

# Push robot used by .forgejo/workflows/dagster-build.yml. Kept separate from
# the pull robot so the user-code deployment, which only needs to pull, never
# holds push credentials.
resource "harbor_robot_account" "push" {
  name        = "push"
  description = "Image-push robot used by the Forgejo Actions dagster-build workflow"
  level       = "project"
  duration    = -1
  permissions {
    kind      = "project"
    namespace = harbor_project.dagster.name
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

# The Forgejo-side `fortune` repo is already created by
# flux-apps/data-workflows/data-workflows-docker-registry/tofu. Look it up here
# so we can attach more Actions secrets without re-declaring ownership.
data "forgejo_repository" "fortune" {
  owner = "platform-admin"
  name  = "fortune"
}

# Repo-scoped Actions secrets — the Harbor push-robot username + token, scoped
# to the dagster project. Referenced as
# ${{ secrets.DAGSTER_HARBOR_USERNAME }} / ${{ secrets.DAGSTER_HARBOR_TOKEN }}
# in .forgejo/workflows/dagster-build.yml.
resource "forgejo_repository_action_secret" "harbor_username" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "DAGSTER_HARBOR_USERNAME"
  data          = harbor_robot_account.push.full_name
}

resource "forgejo_repository_action_secret" "harbor_token" {
  repository_id = data.forgejo_repository.fortune.id
  name          = "DAGSTER_HARBOR_TOKEN"
  data          = harbor_robot_account.push.secret
}
