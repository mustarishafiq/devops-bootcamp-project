output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.devops_vpc.id
}

output "web_instance_id" {
  description = "Web Server EC2 instance ID"
  value       = aws_instance.web.id
}

output "web_public_ip" {
  description = "Web Server Elastic IP"
  value       = aws_eip.web.public_ip
}

output "controller_instance_id" {
  description = "Ansible Controller EC2 instance ID"
  value       = aws_instance.controller.id
}

output "monitoring_instance_id" {
  description = "Monitoring Server EC2 instance ID"
  value       = aws_instance.monitoring.id
}

output "ecr_repository_url" {
  description = "Private ECR repository URL"
  value       = aws_ecr_repository.app.repository_url
}

output "ansible_ssm_bucket" {
  description = "S3 staging bucket used by Ansible aws_ssm connection plugin"
  value       = aws_s3_bucket.ansible_ssm.bucket
}

output "cloudflare_tunnel_token" {
  description = "Cloudflare Tunnel token for cloudflared container on monitoring server"
  value       = var.enable_cloudflare ? cloudflare_zero_trust_tunnel_cloudflared.monitoring[0].tunnel_token : ""
  sensitive   = true
}

output "app_url" {
  description = "Public Web Application URL"
  value       = "https://web.${var.domain_name}"
}

output "monitoring_url" {
  description = "Public Grafana Monitoring URL (via Cloudflare Tunnel)"
  value       = "https://monitoring.${var.domain_name}"
}

output "docs_url" {
  description = "GitHub Pages Custom Domain Documentation URL"
  value       = "https://docs.${var.domain_name}"
}
