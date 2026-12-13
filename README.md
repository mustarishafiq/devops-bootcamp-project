# DevOps Bootcamp 2026 - Final Project

Projek akhir DevOps Bootcamp oleh **mustarishafiq**. Sistem ini menyediakan infrastruktur AWS dan Cloudflare menggunakan Terraform, mengurus konfigurasi pelayan secara idempoten dari Ansible Controller melalui AWS SSM (tanpa port 22), menerbitkan aplikasi web (`Infratify/ship`) ke Amazon ECR, memantau prestasi pelayan menggunakan Prometheus dan Grafana melalui Cloudflare Tunnel, serta mengautomasikan semakan dan penerbitan melalui GitHub Actions.

---

## Pautan Projek

| Komponen | URL |
|---|---|
| **Aplikasi Web** | https://web.pocketherbals.com |
| **Dashboard Grafana** | https://monitoring.pocketherbals.com |
| **Repositori GitHub** | https://github.com/mustarishafiq/devops-bootcamp-project |
| **Dokumentasi (GitHub Pages)** | https://docs.pocketherbals.com |

---

## Arkitektur Sistem

```text
Internet
  ├── https://web.pocketherbals.com        --> Cloudflare (SSL Flexible) --> Elastic IP --> Web Server (10.0.0.5)
  │                                                                                          ├── ship-web (:80)
  │                                                                                          └── node_exporter (:9100 <- 10.0.0.136 only)
  └── https://monitoring.pocketherbals.com --> Cloudflare Tunnel (outbound) --------------> Monitoring Server (10.0.0.136, Private Subnet)
                                                                                             ├── cloudflared
                                                                                             ├── Grafana (:3000, volume: grafana-data)
                                                                                             └── Prometheus (:9090, bind: prometheus.yaml)

Ansible Controller (10.0.0.135, Private Subnet)
  └── Menjalankan semua playbook melalui AWS SSM (tiada port 22 dibuka) ke 10.0.0.5 & 10.0.0.136
```

### Komponen AWS (`ap-southeast-1`)

| Sumber | Nama / Nilai |
|---|---|
| **S3 Terraform State** | `devops-bootcamp-terraform-mustarishafiq` (versioned, encrypted, `use_lockfile = true`) |
| **Amazon ECR (Private)** | `devops-bootcamp/final-project-mustarishafiq` |
| **VPC** | `devops-vpc` (`10.0.0.0/24`) |
| **Public Subnet** | `devops-public-subnet` (`10.0.0.0/25`), `devops-igw`, `devops-public-route` |
| **Private Subnet** | `devops-private-subnet` (`10.0.0.128/25`), `devops-ngw`, `devops-private-route` |
| **Public Security Group** | `devops-public-sg` (Port `80` dari `0.0.0.0/0`, Port `9100` dari `10.0.0.136/32`, tiada port `22`) |
| **Private Security Group** | `devops-private-sg` (Tiada port masuk dibuka) |
| **Web Server EC2** | `10.0.0.5`, Elastic IP, IAM role terhad kepada SSM dan ECR pull bagi repo ini |
| **Ansible Controller EC2** | `10.0.0.135`, IAM role terhad kepada sesi SSM ke pelayan web dan monitoring |
| **Monitoring Server EC2** | `10.0.0.136`, IAM role terhad kepada SSM sahaja (tiada akses ECR) |

---

## Struktur Repositori

```text
devops-bootcamp-project/
├── app/                         # Aplikasi Infratify/ship, multi-stage Dockerfile & nginx.conf
├── terraform/                   # IaC AWS (VPC, SG, IAM, ECR, EC2) & Cloudflare (DNS, SSL, Tunnel)
├── ansible/                     # Inventory SSM, playbook idempoten, Prometheus & Grafana provisioning
│   ├── inventory/hosts.yml
│   ├── playbooks/
│   │   ├── docker.yml           # Pasang Docker melalui role Galaxy geerlingguy.docker
│   │   ├── web.yml              # Pull imej ECR (IAM role), deploy ship-web & node_exporter
│   │   └── monitoring.yml       # Docker Compose: Prometheus, Grafana & cloudflared
│   ├── templates/
│   └── files/grafana/           # Datasource Prometheus & dashboard JSON
├── docs/                        # Tangkapan skrin pengesahan
├── .github/workflows/
│   ├── pages.yml                # Terbit README.md ke GitHub Pages (docs.pocketherbals.com)
│   ├── lint.yml                 # Semakan format Terraform, preflight app & sintaks Ansible
│   ├── terraform-plan.yml       # Semakan terraform plan pada setiap Pull Request
│   └── build-deploy.yml         # Bina & push imej ke ECR serta deploy ke web server via SSM
└── README.md
```

---

## Panduan Pelaksanaan

### 1. Infrastruktur AWS & Cloudflare (Terraform)

```bash
# Cipta bucket state S3 terlebih dahulu
aws s3api create-bucket \
  --bucket devops-bootcamp-terraform-mustarishafiq \
  --region ap-southeast-1 \
  --create-bucket-configuration LocationConstraint=ap-southeast-1

# Init, semak dan apply Terraform
cd terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
```

### 2. Bina & Tolak Imej Multi-Stage ke Amazon ECR

```bash
cd app
aws ecr get-login-password --region ap-southeast-1 \
  | docker login --username AWS --password-stdin 180111006469.dkr.ecr.ap-southeast-1.amazonaws.com

docker build --platform linux/amd64 \
  -t 180111006469.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-mustarishafiq:latest .

docker push 180111006469.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-mustarishafiq:latest
```

### 3. Konfigurasi Pelayan dari Ansible Controller

Semua konfigurasi dijalankan dari dalam Ansible Controller (`10.0.0.135`) menggunakan `community.aws.aws_ssm` tanpa perlu membuka port SSH 22:

```bash
# Masuk ke Ansible Controller melalui AWS SSM
aws ssm start-session --target <CONTROLLER_INSTANCE_ID> --region ap-southeast-1

# Di dalam controller (10.0.0.135):
cd /opt/ansible
export WEB_INSTANCE_ID=<WEB_INSTANCE_ID>
export MONITORING_INSTANCE_ID=<MONITORING_INSTANCE_ID>
export CLOUDFLARE_TUNNEL_TOKEN=<TUNNEL_TOKEN>
export GRAFANA_ADMIN_PASSWORD=<GRAFANA_PASSWORD>

# Larian pertama
ansible-playbook site.yml

# Larian kedua untuk sahkan idempotensi (changed=0)
ansible-playbook site.yml
```

### 4. Pemantauan & Akses Selamat

- **Web App (`https://web.pocketherbals.com`)**: Trafik melalui Cloudflare (SSL Flexible) ke Elastic IP pelayan web pada port `80`.
- **Metrik Web Server**: `node_exporter` berjalan pada `10.0.0.5:9100` dan dihadkan dalam Security Group kepada `10.0.0.136/32` sahaja.
- **Prometheus**: Menggunakan bind mount `prometheus.yaml` untuk mengumpul metrik CPU, memori, cakera, dan rangkaian dari `10.0.0.5:9100`.
- **Grafana (`https://monitoring.pocketherbals.com`)**: Data dikekalkan dengan named volume `grafana-data`, diprovisikan bersama sumber data Prometheus dan dashboard `DevOps Bootcamp — Web Server (10.0.0.5) Metrics`, serta didedahkan hanya melalui Cloudflare Tunnel tanpa sebarang port masuk pada pelayan monitoring.

---

## Tangkapan Skrin

### Aplikasi Web (`https://web.pocketherbals.com`)

![Aplikasi Web Mustari Explorer](docs/web-app-mustari-explorer.png)

### Dashboard Grafana (`https://monitoring.pocketherbals.com`)

![Dashboard Grafana Web Server Metrics](docs/grafana-web-server-metrics.png)

---

## Automasi & Keselamatan Tambahan

- **Liputan IaC penuh**: Semua sumber AWS dan Cloudflare (rekod DNS, tetapan SSL Flexible, dan Zero Trust Tunnel) diuruskan dalam Terraform.
- **Akses tanpa port 22**: Sambungan Ansible dan pentadbiran pelayan menggunakan AWS SSM sepenuhnya; tiada peraturan ingress SSH dibuka pada mana-mana Security Group.
- **IAM least privilege**: Setiap pelayan (`web`, `controller`, `monitoring`) mempunyai peranan IAM berasingan mengikut keperluan tugas masing-masing.
- **Pipeline CI/CD**:
  - `lint.yml` menyemak format Terraform, ujian preflight aplikasi, dan sintaks Ansible pada setiap push/PR.
  - `terraform-plan.yml` menjalankan `terraform plan` secara automatik pada Pull Request yang melibatkan `terraform/`.
  - `build-deploy.yml` membina imej, menolak ke ECR, dan mengemas kini container di pelayan web melalui AWS SSM.
  - `pages.yml` menerbitkan dokumentasi ini ke domain sendiri (`https://docs.pocketherbals.com`).
