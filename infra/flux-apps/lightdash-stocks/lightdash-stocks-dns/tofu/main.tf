terraform {
  required_version = ">= 1.0"

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.45"
    }
  }

  backend "kubernetes" {
    secret_suffix = "lightdash-stocks-dns"
    namespace     = "flux-system"
  }
}

variable "cloudflare_api_token" {
  type      = string
  sensitive = true
}

variable "cloudflare_zone_id" {
  type = string
}

variable "hcloud_token" {
  type      = string
  sensitive = true
}

variable "record_name" {
  type        = string
  description = "Record name within the example.com zone (e.g. lightdash.stocks)."
}

variable "traefik_lb_name" {
  type = string
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

provider "hcloud" {
  token = var.hcloud_token
}

data "hcloud_load_balancer" "traefik" {
  name = var.traefik_lb_name
}

# Public A record for the stocks Lightdash, pointed at the Hetzner traefik LB.
# proxied = false (DNS-only) so cert-manager DNS-01/HTTP-01 can issue the cert
# and traefik terminates TLS on the websecure entrypoint — same as the other
# public hosts (auth, headscale, …).
resource "cloudflare_record" "lightdash_stocks" {
  zone_id = var.cloudflare_zone_id
  name    = var.record_name
  content = data.hcloud_load_balancer.traefik.ipv4
  type    = "A"
  proxied = false
  comment = "Public stocks Lightdash BI (Authentik-gated, no VPN)"
}
