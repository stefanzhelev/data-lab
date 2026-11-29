terraform {
  required_version = ">= 1.5"
  required_providers {
    lightdash = {
      source  = "ubie-oss/lightdash"
      version = "~> 0.14"
    }
  }
  backend "kubernetes" {
    secret_suffix = "lightdash-stocks-connections"
    namespace     = "flux-system"
  }
}

variable "lightdash_host" {
  type = string
}

variable "lightdash_token" {
  type      = string
  sensitive = true
}

variable "project_name" {
  type        = string
  description = "Name of the dbt project to look up by name (matches `name:` in dbt_project.yml)."
}

provider "lightdash" {
  host  = var.lightdash_host
  token = var.lightdash_token
}

data "lightdash_organization" "this" {}

data "lightdash_projects" "all" {
  organization_uuid = data.lightdash_organization.this.organization_uuid
}

locals {
  project_uuid = one([
    for p in data.lightdash_projects.all.projects : p.project_uuid
    if p.name == var.project_name
  ])
}

# Stub group resource — replace `members = []` with real user_uuid entries
# (lookup via data "lightdash_organization_members") once the project has
# real users beyond the bootstrap admin.
resource "lightdash_group" "viewers" {
  organization_uuid = data.lightdash_organization.this.organization_uuid
  name              = "viewers"
  members           = []
}

output "project_uuid" {
  value = local.project_uuid
}

output "organization_uuid" {
  value = data.lightdash_organization.this.organization_uuid
}
