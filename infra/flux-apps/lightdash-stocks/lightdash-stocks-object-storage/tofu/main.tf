terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "kubernetes" {
    secret_suffix = "lightdash-stocks-object-storage"
    namespace     = "flux-system"
  }
}

variable "endpoint" {
  type        = string
  description = "Hetzner Object Storage endpoint URL, e.g. https://fsn1.your-objectstorage.com"
}

variable "access_key" {
  type      = string
  sensitive = true
}

variable "secret_key" {
  type      = string
  sensitive = true
}

variable "bucket" {
  type        = string
  description = "Bucket name for Lightdash's results cache."
}

# Hetzner exposes its Object Storage as S3-compatible. The AWS provider
# talks to it by overriding the s3 endpoint and forcing path-style
# addressing. The region must match the regional hostname prefix
# (fsn1/nbg1/hel1) — SigV4 signs against it.
locals {
  region = replace(replace(replace(var.endpoint, "https://", ""), "http://", ""), ".your-objectstorage.com", "")
}

provider "aws" {
  region     = local.region
  access_key = var.access_key
  secret_key = var.secret_key
  # skip_region_validation is required because the AWS provider whitelists
  # only AWS-owned regions (us-east-1, eu-central-1, …) and rejects
  # Hetzner's fsn1/nbg1/hel1 location prefixes outright.
  skip_region_validation      = true
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    s3 = var.endpoint
  }
}

# Lightdash's results cache. Used by the ClickHouse warehouse driver to
# spill paginated query results — without this the explorer surfaces
# "Native pagination not supported" because dbt-clickhouse cannot serve
# native pagination. Cache contents are ephemeral, so force_destroy is
# safe: a `tofu destroy` will only drop disposable cache entries, not
# user-authored content.
resource "aws_s3_bucket" "lightdash_results" {
  bucket        = var.bucket
  force_destroy = true
}
