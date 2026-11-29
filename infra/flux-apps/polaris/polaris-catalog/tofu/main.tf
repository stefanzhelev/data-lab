terraform {
  required_version = ">= 1.0"

  required_providers {
    # No Polaris Terraform provider exists; the generic REST provider drives
    # the Polaris management API (/api/management/v1) instead.
    restapi = {
      source  = "Mastercard/restapi"
      version = "~> 3.0"
    }
  }

  backend "kubernetes" {
    secret_suffix = "polaris-catalog"
    namespace     = "flux-system"
  }
}

variable "polaris_url" {
  type = string
}

variable "root_client_id" {
  type      = string
  sensitive = true
}

variable "root_client_secret" {
  type      = string
  sensitive = true
}

variable "s3_endpoint" {
  type        = string
  description = "Hetzner Object Storage endpoint URL, e.g. https://fsn1.your-objectstorage.com"
}

variable "catalog_name" {
  type = string
}

variable "bucket" {
  type = string
}

locals {
  # fsn1 / nbg1 / hel1 — the regional prefix SigV4 signs against.
  s3_region = regex("^https?://([^.]+)\\.", var.s3_endpoint)[0]
}

# Root principal → OAuth client-credentials token (PRINCIPAL_ROLE:ALL grants
# service_admin, which may create catalogs).
provider "restapi" {
  uri = var.polaris_url

  oauth_client_credentials {
    oauth_client_id      = var.root_client_id
    oauth_client_secret  = var.root_client_secret
    oauth_token_endpoint = "${var.polaris_url}/api/catalog/v1/oauth/tokens"
    oauth_scopes         = ["PRINCIPAL_ROLE:ALL"]
  }
}

# The datalake catalog. Creating it also creates its `catalog_admin` catalog
# role and grants it to service_admin, so the root principal can use it
# straight away; per-engine principals/roles come with the engines.
#
# Storage: Hetzner Object Storage has no STS, so stsUnavailable=true (no
# credential vending — engines bring their own S3 key) and kmsUnavailable=true.
# pathStyleAccess keeps clients off virtual-host bucket DNS.
#
# restapi quirks: POST takes {"catalog": {...}} but GET returns the bare
# catalog, so server-side drift is ignored (it would always differ), and since
# the update endpoint wants a different body (UpdateCatalogRequest) any change
# to `data` is a replace instead of a PUT. DELETE refuses a non-empty catalog,
# which makes an accidental replace fail safe rather than drop tables.
resource "restapi_object" "catalog" {
  path         = "/api/management/v1/catalogs"
  object_id    = var.catalog_name
  read_path    = "/api/management/v1/catalogs/{id}"
  destroy_path = "/api/management/v1/catalogs/{id}"

  ignore_all_server_changes = true
  force_new                 = ["catalog"]

  data = jsonencode({
    catalog = {
      name = var.catalog_name
      type = "INTERNAL"
      properties = {
        "default-base-location" = "s3://${var.bucket}/${var.catalog_name}"
      }
      storageConfigInfo = {
        storageType      = "S3"
        allowedLocations = ["s3://${var.bucket}/${var.catalog_name}"]
        endpoint         = var.s3_endpoint
        region           = local.s3_region
        pathStyleAccess  = true
        stsUnavailable   = true
        kmsUnavailable   = true
      }
    }
  })
}
