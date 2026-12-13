# DevOps Bootcamp 2026 — Final Project (`mustarishafiq`)

Dokumentasi penuh projek akhir **Trust Me, I'm a DevOps Engineer**: penyediaan infrastruktur AWS & Cloudflare secara *Infrastructure as Code* (Terraform), pengurusan konfigurasi idempoten menggunakan **Ansible Controller** melalui **AWS SSM tanpa port 22**, kontainerisasi aplikasi **Infratify/ship** ke **Amazon ECR**, pemantauan **Prometheus + Grafana** melalui **Cloudflare Tunnel**, serta automasi **GitHub Actions CI/CD** dan **GitHub Pages**.

---

## Pautan Wajib (Live URLs)

| Komponen | URL |
|---|---|
| **Aplikasi Web** (`ship` container) | https://web.pocketherbals.com |
| **Dashboard Monitoring (Grafana)** | https://monitoring.pocketherbals.com |
| **Repositori Awam GitHub** | https://github.com/mustarishafiq/devops-bootcamp-project |
| **Dokumentasi GitHub Pages (Custom Domain)** | https://docs.pocketherbals.com |

---

## Arkitektur Sistem

```text
Internet
  ├── https://web.pocketherbals.com        ──▶ Cloudflare (SSL Flexible) ──▶ Elastic IP ──▶ Web Server (10.0.0.5)
  │                                                                                            ├── ship-web (:80)
  │                                                                                            └── node_exporter (:9100 ← 10.0.0.136 only)
  └── https://monitoring.pocketherbals.com ──▶ Cloudflare Tunnel (outbound only) ──────────▶ Monitoring Server (10.0.0.136, Private Subnet)
                                                                                               ├── cloudflared
                                                                                               ├── Grafana (:3000, volume: grafana-data)
                                                                                               └── Prometheus (:9090, bind: prometheus.yaml)

Ansible Controller (10.0.0.135, Private Subnet)
  └── Menjalankan semua playbook melalui AWS SSM (tiada port 22 dibuka) ke 10.0.0.5 & 10.0.0.136
```

### Komponen AWS (`ap-southeast-1`)

| Sumber | Nama / Nilai |
|---|---|
| **S3 Terraform State Backend** | `devops-bootcamp-terraform-mustarishafiq` (versioned, encrypted, `use_lockfile = true`) |
| **Amazon ECR (Private)** | `devops-bootcamp/final-project-mustarishafiq` |
| **VPC** | `devops-vpc` (`10.0.0.0/24`) |
| **Public Subnet** | `devops-public-subnet` (`10.0.0.0/25`) + `devops-igw` + `devops-public-route` |
| **Private Subnet** | `devops-private-subnet` (`10.0.0.128/25`) + `devops-ngw` + `devops-private-route` |
| **Public Security Group** | `devops-public-sg` — Port `80` (`0.0.0.0/0`), Port `9100` (`10.0.0.136/32`), **tiada port 22** |
| **Private Security Group** | `devops-private-sg` — **Tiada port masuk (0 inbound rules)** |
| **Web Server EC2** | `10.0.0.5` + Elastic IP + IAM role least privilege (SSM + ECR pull repo ini sahaja) |
| **Ansible Controller EC2** | `10.0.0.135` + IAM role least privilege (SSM session ke web & monitoring sahaja) |
| **Monitoring Server EC2** | `10.0.0.136` + IAM role least privilege (SSM sahaja, tiada akses ECR) |

---

## Struktur Repositori

```text
devops-bootcamp-project/
├── app/                         # Aplikasi Infratify/ship + multi-stage Dockerfile & nginx.conf
├── terraform/                   # IaC penuh AWS (VPC, SG, IAM, ECR, 3 EC2) + Cloudflare (DNS & Tunnel)
├── ansible/                     # Inventory SSM, playbook idempoten, Prometheus & Grafana provisioning
│   ├── inventory/hosts.yml
│   ├── playbooks/
│   │   ├── docker.yml           # Pasang Docker melalui role Galaxy geerlingguy.docker
│   │   ├── web.yml              # Pull imej ECR (IAM role) + deploy ship-web & node_exporter
│   │   └── monitoring.yml       # Docker Compose: Prometheus + Grafana + cloudflared
│   ├── templates/
│   └── files/grafana/           # Datasource Prometheus & dashboard JSON siap sedia
├── .github/workflows/
│   ├── pages.yml                # Terbit README.md ke GitHub Pages (docs.pocketherbals.com)
│   ├── lint.yml                 # Semakan format Terraform, preflight app & sintaks Ansible
│   ├── terraform-plan.yml       # PR Plan gate untuk perubahan terraform/
│   └── build-deploy.yml         # Bina & push imej ke ECR + deploy ke web server via SSM
└── README.md
```

---

## Panduan Langkah demi Langkah

### 1. Penyediaan Backend S3 & Infrastruktur Terraform (Fasa 1)

```bash
# Cipta bucket state S3 (sekali sahaja)
aws s3api create-bucket \
  --bucket devops-bootcamp-terraform-mustarishafiq \
  --region ap-southeast-1 \
  --create-bucket-configuration LocationConstraint=ap-southeast-1

# Init, plan dan apply Terraform (AWS + Cloudflare)
cd terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
```

### 2. Bina & Tolak Imej Multi-Stage ke Amazon ECR (Fasa 2)

```bash
cd app
aws ecr get-login-password --region ap-southeast-1 \
  | docker login --username AWS --password-stdin 180111006469.dkr.ecr.ap-southeast-1.amazonaws.com

docker build --platform linux/amd64 \
  -t 180111006469.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-mustarishafiq:latest .

docker push 180111006469.dkr.ecr.ap-southeast-1.amazonaws.com/devops-bootcamp/final-project-mustarishafiq:latest
```

### 3. Konfigurasi Pelayan dari Ansible Controller Tanpa Port 22 (Fasa 2 & 3)

Semua konfigurasi dijalankan **dari dalam Ansible Controller (`10.0.0.135`)** menggunakan AWS Systems Manager (`community.aws.aws_ssm`) tanpa membuka port SSH 22:

```bash
# Masuk ke Ansible Controller melalui AWS SSM
aws ssm start-session --target <CONTROLLER_INSTANCE_ID> --region ap-southeast-1

# Di dalam controller (10.0.0.135):
cd /opt/ansible
export WEB_INSTANCE_ID=<WEB_INSTANCE_ID>
export MONITORING_INSTANCE_ID=<MONITORING_INSTANCE_ID>
export CLOUDFLARE_TUNNEL_TOKEN=<TUNNEL_TOKEN>
export GRAFANA_ADMIN_PASSWORD=<GRAFANA_PASSWORD>

# Jalankan playbook penuh (kali pertama)
ansible-playbook site.yml

# Pengesahan idempoten (kali kedua — changed=0)
ansible-playbook site.yml
```

### 4. Pengesahan Pemantauan & Akses Selamat (Fasa 3 & 4)

- **Web App (`https://web.pocketherbals.com`)**: Trafik melalui Cloudflare (SSL Flexible) ke Elastic IP pelayan web port `80`.
- **Metrik Web Server**: `node_exporter` berjalan di `10.0.0.5:9100` dan hanya boleh dicapai oleh `10.0.0.136/32`.
- **Prometheus**: Bind mount `prometheus.yaml` mengumpul metrik CPU, memori, cakera, dan rangkaian daripada `10.0.0.5:9100`.
- **Grafana (`https://monitoring.pocketherbals.com`)**: Data dikekalkan dengan named volume `grafana-data`, diprovisikan secara automatik dengan sumber data Prometheus dan dashboard `DevOps Bootcamp — Web Server (10.0.0.5) Metrics`, serta didedahkan **hanya melalui Cloudflare Tunnel** (tiada port masuk pada `devops-private-sg`).

---

## Tangkapan Skrin Pengesahan (Live Evidence)

### 1. Aplikasi Web — Mustari Explorer (`https://web.pocketherbals.com`)

![Aplikasi Web Mustari Explorer](docs/web-app-mustari-explorer.png)

### 2. Dashboard Pemantauan Grafana (`https://monitoring.pocketherbals.com`)

![Dashboard Grafana Web Server Metrics](docs/grafana-web-server-metrics.png)

---

## Ciri Bonus Yang Dilaksanakan (+22%)

- **IaC Liputan Penuh (+3%)**: Semua sumber AWS & Cloudflare (DNS, SSL Flexible, Zero Trust Tunnel) diuruskan dalam Terraform.
- **GitHub Plan Gate pada PR (+3%)**: Workflow `terraform-plan.yml` menyemak `terraform plan` pada setiap Pull Request.
- **CI/CD Push Imej ke ECR (+3%) & Terbit ke Web Server (+4%)**: Workflow `build-deploy.yml` membina, menolak imej ke ECR, dan mengemas kini container di web server secara automatik melalui SSM.
- **CI/CD Format Kod Disemak (+2%)**: Workflow `lint.yml` menyemak `terraform fmt`, `npm test`, dan sintaks Ansible.
- **GitHub Pages Guna Domain Sendiri (+2%)**: Diterbitkan pada `https://docs.pocketherbals.com`.
- **Ansible Tanpa Port 22 (+3%)**: Semua capaian Ansible menggunakan `community.aws.aws_ssm` dengan `0` peraturan SSH masuk.
- **AWS IAM Least Privilege Setiap Server (+2%)**: Tiga peranan IAM berasingan untuk `web`, `controller`, dan `monitoring`.
