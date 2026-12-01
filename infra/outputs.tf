output "lab_url" {
  value = "https://${local.lab_domain}/"
}

output "tool_pages_dev" {
  description = "pages.dev host of each BI tool's Pages project (bi/static-html/functions/_middleware.js forwards to them)"
  value       = { for k, p in cloudflare_pages_project.tool : k => p.subdomain }
}

output "pages_dev_url" {
  value = "https://${cloudflare_pages_project.lab.subdomain}/"
}

# The R2 key pair of cloudflare_account_token.r2_data (object read/write on the bucket), for
# R2_ACCESS_KEY_ID / R2_SECRET_ACCESS_KEY in .env, which bi/deploy.py reads:
#   tofu output -raw r2_access_key_id; tofu output -raw r2_secret_access_key
output "r2_access_key_id" {
  value     = cloudflare_account_token.r2_data.id
  sensitive = true
}

output "r2_secret_access_key" {
  value     = sha256(cloudflare_account_token.r2_data.value)
  sensitive = true
}
