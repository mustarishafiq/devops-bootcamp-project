variable "student_name" {
  description = "Student identifier used in AWS resource names"
  type        = string
  default     = "mustarishafiq"
}

variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "ap-southeast-1"
}

variable "availability_zone" {
  description = "Availability zone for subnets and EC2 instances"
  type        = string
  default     = "ap-southeast-1a"
}

variable "domain_name" {
  description = "Root Cloudflare domain name"
  type        = string
  default     = "pocketherbals.com"
}

variable "github_username" {
  description = "GitHub username for GitHub Pages custom domain CNAME"
  type        = string
  default     = "mustarishafiq"
}

variable "enable_cloudflare" {
  description = "Manage Cloudflare DNS records, SSL mode, and Zero Trust Tunnel via Terraform"
  type        = bool
  default     = true
}

variable "cloudflare_account_id" {
  description = "Cloudflare Account ID (required when enable_cloudflare = true)"
  type        = string
  default     = ""
}

variable "web_instance_type" {
  description = "EC2 instance type for web server"
  type        = string
  default     = "t3.micro"
}

variable "controller_instance_type" {
  description = "EC2 instance type for Ansible controller"
  type        = string
  default     = "t3.micro"
}

variable "monitoring_instance_type" {
  description = "EC2 instance type for Prometheus + Grafana monitoring server"
  type        = string
  default     = "t3.small"
}
