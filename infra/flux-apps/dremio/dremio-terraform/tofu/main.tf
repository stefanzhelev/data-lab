terraform {}

# ---------------------------------------------------------------------------
# Variables — all fed via TF_VAR_* environment variables from K8s Secret
# ---------------------------------------------------------------------------

variable "dremio_url" {
  type = string
}

variable "admin_username" {
  type = string
}

variable "admin_password" {
  type      = string
  sensitive = true
}

variable "airflow_username" {
  type = string
}

variable "airflow_password" {
  type      = string
  sensitive = true
}

variable "rayazo_username" {
  type = string
}

variable "rayazo_password" {
  type      = string
  sensitive = true
}

variable "nessie_endpoint" {
  type = string
}

variable "nessie_s3_access_key" {
  type      = string
  sensitive = true
}

variable "nessie_s3_secret_key" {
  type      = string
  sensitive = true
}

variable "nessie_s3_endpoint" {
  type = string
}

variable "nessie_s3_bucket" {
  type = string
}

variable "s3_source_access_key" {
  type      = string
  sensitive = true
}

variable "s3_source_secret_key" {
  type      = string
  sensitive = true
}

variable "s3_source_endpoint" {
  type = string
}

variable "s3_source_bucket" {
  type = string
}

# ---------------------------------------------------------------------------
# Step 1: Bootstrap first admin user
# Only succeeds on a fresh Dremio instance (no existing users).
# Fails gracefully if users already exist.
# ---------------------------------------------------------------------------

resource "terraform_data" "bootstrap_admin" {
  input = var.admin_password

  provisioner "local-exec" {
    command = "${path.module}/scripts/bootstrap-admin.sh"

    environment = {
      DREMIO_URL     = var.dremio_url
      ADMIN_USERNAME = var.admin_username
      ADMIN_PASSWORD = var.admin_password
    }
  }
}

# ---------------------------------------------------------------------------
# Step 2: Create airflow service user
# ---------------------------------------------------------------------------

resource "terraform_data" "create_airflow_user" {
  depends_on = [terraform_data.bootstrap_admin]
  input      = var.airflow_password

  provisioner "local-exec" {
    command = "${path.module}/scripts/create-airflow-user.sh"

    environment = {
      DREMIO_URL       = var.dremio_url
      ADMIN_USERNAME   = var.admin_username
      ADMIN_PASSWORD   = var.admin_password
      AIRFLOW_USERNAME = var.airflow_username
      AIRFLOW_PASSWORD = var.airflow_password
    }
  }
}

# ---------------------------------------------------------------------------
# Step 3: Create rayazo user
# ---------------------------------------------------------------------------

resource "terraform_data" "create_rayazo_user" {
  depends_on = [terraform_data.bootstrap_admin]
  input      = var.rayazo_password

  provisioner "local-exec" {
    command = "${path.module}/scripts/create-rayazo-user.sh"

    environment = {
      DREMIO_URL      = var.dremio_url
      ADMIN_USERNAME  = var.admin_username
      ADMIN_PASSWORD  = var.admin_password
      RAYAZO_USERNAME = var.rayazo_username
      RAYAZO_PASSWORD = var.rayazo_password
    }
  }
}

# ---------------------------------------------------------------------------
# Step 4: Create Nessie source (external S3)
# ---------------------------------------------------------------------------

resource "terraform_data" "create_nessie_source" {
  depends_on = [terraform_data.bootstrap_admin]
  input      = "${var.nessie_endpoint}|${var.nessie_s3_access_key}|${var.nessie_s3_endpoint}|v2-no-endpoint-override"

  provisioner "local-exec" {
    command = "${path.module}/scripts/create-nessie-source.sh"

    environment = {
      DREMIO_URL         = var.dremio_url
      ADMIN_USERNAME     = var.admin_username
      ADMIN_PASSWORD     = var.admin_password
      NESSIE_ENDPOINT    = var.nessie_endpoint
      NESSIE_S3_KEY      = var.nessie_s3_access_key
      NESSIE_S3_SECRET   = var.nessie_s3_secret_key
      NESSIE_S3_ENDPOINT = var.nessie_s3_endpoint
      NESSIE_S3_BUCKET   = var.nessie_s3_bucket
    }
  }
}

# ---------------------------------------------------------------------------
# Step 5: Create S3 Object Storage source (for dlt staging)
# ---------------------------------------------------------------------------

resource "terraform_data" "create_s3_source" {
  depends_on = [terraform_data.bootstrap_admin]
  input      = "${var.s3_source_access_key}|${var.s3_source_endpoint}|${var.s3_source_bucket}"

  provisioner "local-exec" {
    command = "${path.module}/scripts/create-s3-source.sh"

    environment = {
      DREMIO_URL         = var.dremio_url
      ADMIN_USERNAME     = var.admin_username
      ADMIN_PASSWORD     = var.admin_password
      S3_SOURCE_KEY      = var.s3_source_access_key
      S3_SOURCE_SECRET   = var.s3_source_secret_key
      S3_SOURCE_ENDPOINT = var.s3_source_endpoint
      S3_SOURCE_BUCKET   = var.s3_source_bucket
    }
  }
}

# ---------------------------------------------------------------------------
# Step 6: Set Dremio support keys
# ---------------------------------------------------------------------------

resource "terraform_data" "set_support_keys" {
  depends_on = [terraform_data.bootstrap_admin]
  input      = "planner.leaf_limit_size=1000000000"

  provisioner "local-exec" {
    command = "${path.module}/scripts/set-support-keys.sh"

    environment = {
      DREMIO_URL     = var.dremio_url
      ADMIN_USERNAME = var.admin_username
      ADMIN_PASSWORD = var.admin_password
      SUPPORT_KEY    = "planner.leaf_limit_size"
      SUPPORT_VALUE  = "1000000000"
    }
  }
}
