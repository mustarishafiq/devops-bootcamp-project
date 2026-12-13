data "cloudflare_zone" "main" {
  count = var.enable_cloudflare ? 1 : 0
  name  = var.domain_name
}

# SSL/TLS Mode: Flexible (as specified in Slide 10 for HTTP origin on port 80)
resource "cloudflare_zone_settings_override" "ssl_flexible" {
  count   = var.enable_cloudflare ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id

  settings {
    ssl = "flexible"
  }
}

# 1. Web App DNS A Record: web.pocketherbals.com -> Web Server Elastic IP (Proxied)
resource "cloudflare_record" "web" {
  count   = var.enable_cloudflare ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id
  name    = "web"
  type    = "A"
  content = aws_eip.web.public_ip
  proxied = true
  ttl     = 1
  comment = "DevOps Bootcamp Final Project - Web Server Elastic IP"
}

# 2. Cloudflare Zero Trust Tunnel for Monitoring Server (Grafana on 10.0.0.136:3000)
resource "random_id" "tunnel_secret" {
  count       = var.enable_cloudflare ? 1 : 0
  byte_length = 32
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "monitoring" {
  count      = var.enable_cloudflare ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "devops-monitoring-${var.student_name}"
  secret     = random_id.tunnel_secret[0].b64_std
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "monitoring" {
  count      = var.enable_cloudflare ? 1 : 0
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.monitoring[0].id

  config {
    ingress_rule {
      hostname = "monitoring.${var.domain_name}"
      service  = "http://grafana:3000"
    }
    ingress_rule {
      service = "http_status:404"
    }
  }
}

resource "cloudflare_record" "monitoring" {
  count   = var.enable_cloudflare ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id
  name    = "monitoring"
  type    = "CNAME"
  content = "${cloudflare_zero_trust_tunnel_cloudflared.monitoring[0].id}.cfargotunnel.com"
  proxied = true
  ttl     = 1
  comment = "DevOps Bootcamp Final Project - Grafana via Cloudflare Tunnel"
}

# 3. Bonus (+2%): GitHub Pages Custom Domain CNAME (docs.pocketherbals.com -> mustarishafiq.github.io)
resource "cloudflare_record" "docs" {
  count   = var.enable_cloudflare ? 1 : 0
  zone_id = data.cloudflare_zone.main[0].id
  name    = "docs"
  type    = "CNAME"
  content = "${var.github_username}.github.io"
  proxied = false
  ttl     = 1
  comment = "DevOps Bootcamp Final Project - GitHub Pages Custom Domain"
}
