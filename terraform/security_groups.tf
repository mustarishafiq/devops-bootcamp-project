# Public Security Group: Web Server (10.0.0.5)
# - Port 80 open to internet (HTTP behind Cloudflare Flexible SSL)
# - Port 9100 open ONLY to Monitoring Server (10.0.0.136/32) for Prometheus node_exporter scrape
# - Port 22 intentionally omitted: Ansible manages targets via AWS SSM (Bonus +3%)
resource "aws_security_group" "public" {
  name        = "devops-public-sg"
  description = "Security group for public web server (HTTP + Prometheus scrape only, no SSH)"
  vpc_id      = aws_vpc.devops_vpc.id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Prometheus node_exporter from monitoring server only"
    from_port   = 9100
    to_port     = 9100
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.136/32"]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "devops-public-sg"
  }
}

# Private Security Group: Ansible Controller (10.0.0.135) & Monitoring Server (10.0.0.136)
# - Zero inbound ports opened: access strictly via AWS SSM & outbound Cloudflare Tunnel
resource "aws_security_group" "private" {
  name        = "devops-private-sg"
  description = "Security group for private servers (zero inbound ports, SSM & outbound only)"
  vpc_id      = aws_vpc.devops_vpc.id

  egress {
    description = "Allow all outbound traffic via NAT Gateway"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "devops-private-sg"
  }
}
