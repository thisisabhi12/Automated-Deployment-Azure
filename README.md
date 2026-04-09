# 🔵🟢 Automated Blue-Green Deployment on Azure

A production-grade, fully automated **Blue-Green deployment pipeline** using:
**Terraform** · **Docker** · **Azure App Service** · **GitHub Actions** · **Azure Monitor** · **Grafana**

---

## 📐 Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                         GitHub Repository                           │
│  push → main ──► GitHub Actions CI/CD Pipeline (5 jobs)            │
└───────────────────────────────┬─────────────────────────────────────┘
                                │
         ┌──────────────────────▼──────────────────────┐
         │  Job 1: Build & Push                        │
         │  docker build → ACR (blue-green-app:<sha>)  │
         └──────────────────────┬──────────────────────┘
                                │
         ┌──────────────────────▼──────────────────────┐
         │  Job 2: Deploy to Green Slot                │
         │  az webapp deploy → staging slot            │
         └──────────────────────┬──────────────────────┘
                                │
         ┌──────────────────────▼──────────────────────┐
         │  Job 3: Smoke Tests                         │
         │  GET /health · GET / · GET /metrics         │
         │  ✅ pass → continue   ❌ fail → stop        │
         └──────────────────────┬──────────────────────┘
                                │ (only if tests pass)
         ┌──────────────────────▼──────────────────────┐
         │  Job 4: Slot Swap                           │
         │  Green ──► Blue (zero-downtime)             │
         │  Auto-rollback if prod health check fails   │
         └──────────────────────┬──────────────────────┘
                                │
         ┌──────────────────────▼──────────────────────┐
         │  Job 5: Notify                              │
         │  Post deployment summary to GitHub commit   │
         └─────────────────────────────────────────────┘

 Azure Infrastructure (provisioned by Terraform):
 ┌──────────┐  ┌────────────────────────────────┐  ┌──────────────────┐
 │   ACR    │  │      Azure App Service         │  │  Traffic Manager │
 │ (images) │  │  Blue (prod) │ Green (staging) │  │  (DNS routing)   │
 └──────────┘  └────────────────────────────────┘  └──────────────────┘
                          │
              ┌───────────▼──────────────┐
              │    Azure Monitor         │
              │  App Insights · Grafana  │
              │  Alert Rules             │
              └──────────────────────────┘
```

---

## 📋 Prerequisites

| Tool | Minimum Version | Install |
|---|---|---|
| Azure CLI | 2.57+ | [docs.microsoft.com](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli) |
| Terraform | 1.7+ | [developer.hashicorp.com](https://developer.hashicorp.com/terraform/install) |
| Docker Desktop | 24+ | [docker.com](https://www.docker.com/products/docker-desktop/) |
| Git | 2.40+ | [git-scm.com](https://git-scm.com) |
| Azure Subscription | — | [portal.azure.com](https://portal.azure.com) |

---

## 🚀 Quick Start

### Step 1 — Clone and configure

```bash
git clone https://github.com/<your-org>/<your-repo>.git
cd "Automated Deployment Azure"
```

Create your Terraform variables file (never commit this):

```bash
cat > terraform/terraform.tfvars <<EOF
acr_name            = "myuniqueacr123"          # globally unique, alphanumeric only
app_name            = "my-blue-green-app"        # globally unique App Service name
resource_group_name = "rg-blue-green-demo"
location            = "East US"
app_service_sku     = "S1"
acr_sku             = "Basic"
project_name        = "bgdemo"
EOF
```

---

### Step 2 — Bootstrap Terraform remote state (one-time)

```bash
# Login to Azure
az login

# Create a storage account for Terraform state
SUFFIX=$RANDOM
az group create -n rg-tfstate -l eastus
az storage account create \
  -n "tfstate${SUFFIX}" \
  -g rg-tfstate \
  --sku Standard_LRS \
  --allow-blob-public-access false

az storage container create \
  -n tfstate \
  --account-name "tfstate${SUFFIX}"

echo "Storage account name: tfstate${SUFFIX}"
```

Edit `terraform/backend.tf` and replace `REPLACE_WITH_YOUR_STORAGE_ACCOUNT` with `tfstate${SUFFIX}`.

---

### Step 3 — Provision Azure Infrastructure

```bash
make tf-init
make tf-plan
make tf-apply
```

This creates:
- ✅ Resource Group
- ✅ Azure Container Registry (ACR)
- ✅ App Service Plan (Linux)
- ✅ **Blue** App Service (production slot)
- ✅ **Green** deployment slot (staging)
- ✅ Traffic Manager profile
- ✅ Log Analytics Workspace
- ✅ Application Insights
- ✅ Azure Managed Grafana
- ✅ 4 Azure Monitor alert rules

Save the outputs — you'll need them for GitHub Secrets:

```bash
make outputs
```

---

### Step 4 — Create an Azure Service Principal for GitHub Actions

```bash
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
az ad sp create-for-rbac \
  --name "sp-github-blue-green" \
  --role Contributor \
  --scopes /subscriptions/$SUBSCRIPTION_ID \
  --sdk-auth
```

Copy the entire JSON output — this becomes `AZURE_CREDENTIALS`.

---

### Step 5 — Configure GitHub Secrets

Go to your repository → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**:

| Secret Name | Value | Where to get it |
|---|---|---|
| `AZURE_CREDENTIALS` | Full JSON from Step 4 | `az ad sp create-for-rbac` output |
| `ACR_LOGIN_SERVER` | `myuniqueacr123.azurecr.io` | `make outputs` → `acr_login_server` |
| `ACR_USERNAME` | ACR admin username | `make outputs` → `acr_admin_username` |
| `ACR_PASSWORD` | ACR admin password | `make outputs` → `acr_admin_password` |
| `AZURE_RESOURCE_GROUP` | `rg-blue-green-demo` | Your `terraform.tfvars` |
| `AZURE_WEBAPP_NAME` | `my-blue-green-app` | Your `terraform.tfvars` |
| `AZURE_SUBSCRIPTION_ID` | Your subscription ID | `az account show --query id -o tsv` |

---

### Step 6 — Trigger your first deployment

Push any change to `main`:

```bash
git add .
git commit -m "feat: initial blue-green deployment setup"
git push origin main
```

Watch the pipeline at: `https://github.com/<org>/<repo>/actions`

---

## 🌐 URLs After Deployment

| Environment | URL |
|---|---|
| **Production (Blue)** | `https://<app-name>.azurewebsites.net` |
| **Staging (Green)** | `https://<app-name>-green.azurewebsites.net` |
| **Traffic Manager** | `https://tm-bgdemo.trafficmanager.net` |
| **Grafana** | From `make outputs` → `grafana_endpoint` |

---

## 🧪 Running Smoke Tests Locally

```bash
# Against local Docker container
make docker-run        # starts container on port 3000
make smoke             # runs smoke_test.sh against localhost:3000

# Against the Green slot directly
SMOKE_BASE_URL=https://<app>-green.azurewebsites.net make smoke
```

Example output:
```
╔══════════════════════════════════════════════════════╗
║           Blue-Green Smoke Test Suite                ║
╚══════════════════════════════════════════════════════╝

  ℹ Target: https://my-app-green.azurewebsites.net

▶ Test 1: GET /health
  ✔ PASS — HTTP 200 OK
  ✔ PASS — Response contains {"status":"ok"}
  ✔ PASS — Slot color correctly reported as "green"

▶ Test 2: GET /
  ✔ PASS — HTTP 200 OK
  ✔ PASS — Response body references green environment

▶ Test 3: GET /metrics
  ✔ PASS — HTTP 200 OK
  ✔ PASS — Prometheus metric 'http_requests_total' present

══════════════════════════════════════════════════════
Results: 7 passed / 0 failed / 7 total
══════════════════════════════════════════════════════
✅ All smoke tests passed — slot swap approved.
```

---

## 📊 Monitoring & Grafana

### Accessing Grafana

1. Get your Grafana URL: `terraform -chdir=terraform output grafana_endpoint`
2. Open the URL in your browser
3. Sign in with your Azure AD credentials (Grafana uses Azure OIDC automatically)
4. Import the dashboard: **Dashboards → Import → Upload JSON** → select `monitoring/grafana-dashboard.json`
5. Set the template variables (Resource Group, App Insights name, App Service Plan)

### Dashboard Panels

| Panel | Metric |
|---|---|
| HTTP Request Rate | Requests per minute |
| Average Response Time | P-avg latency in ms (gauge with thresholds) |
| Failed Requests (5xx) | Count of failed requests as bar chart |
| Exception Count | App exceptions as stat panel |
| CPU Usage % | App Service Plan CPU % |
| Memory Usage % | App Service Plan Memory % |

### Alert Rules

| Alert | Trigger | Severity |
|---|---|---|
| High Error Rate | >10 failed requests in 5 min | Critical |
| High Latency | Avg response >2000ms for 5 min | Warning |
| No Traffic | <1 request in 10 min | Warning |
| Exception Spike | >20 exceptions in 5 min | Warning |

---

## 🔄 Blue-Green Swap Flow (Detailed)

```
GREEN slot (staging):           BLUE slot (production):
  APP_COLOR=green                 APP_COLOR=blue        ← users here
  image: sha-abc123               image: sha-oldxxx
        │
        │  az webapp deployment slot swap
        ▼
GREEN slot (now old prod):      BLUE slot (now new prod):
  APP_COLOR=green  ← sticky      APP_COLOR=blue  ← sticky
  image: sha-oldxxx              image: sha-abc123      ← users here
```

**Why sticky settings?** `APP_COLOR` is a "slot-sticky" setting — it stays with the slot, not the image. So after swap, Blue always shows `blue` and Green always shows `green`, regardless of which image is running. This lets monitoring always distinguish which environment is in production.

---

## 🗂️ Project Structure

```
Automated Deployment Azure/
├── app/
│   ├── index.js               # Express app — /health, /, /metrics
│   ├── package.json
│   ├── Dockerfile             # Multi-stage build
│   └── .dockerignore
│
├── terraform/
│   ├── main.tf                # Root module
│   ├── variables.tf           # All input variables
│   ├── outputs.tf             # URLs, credentials, endpoints
│   ├── backend.tf             # Azure Blob remote state
│   └── modules/
│       ├── acr/               # Azure Container Registry
│       ├── app_service/       # App + Slots (Blue/Green)
│       ├── monitoring/        # Log Analytics + App Insights + Grafana
│       └── traffic_manager/   # DNS-level routing
│
├── .github/
│   └── workflows/
│       └── deploy.yml         # 5-job CI/CD pipeline
│
├── tests/
│   └── smoke_test.sh          # Smoke test suite with retries
│
├── monitoring/
│   ├── grafana-dashboard.json # Pre-built Grafana dashboard
│   └── alert-rules.tf         # Azure Monitor alert rules
│
├── Makefile                   # Developer convenience targets
├── .gitignore
└── README.md
```

---

## 🛠️ Common Commands

```bash
# Infrastructure
make tf-init          # Initialize Terraform (first time)
make tf-plan          # Preview infrastructure changes
make tf-apply         # Apply changes to Azure
make tf-destroy       # Tear down all resources (irreversible!)
make validate-tf      # Lint + validate Terraform

# Docker
make docker-build     # Build image locally
make docker-run       # Run locally on port 3000
make docker-push      # Push to ACR

# Testing
make smoke            # Run smoke tests against localhost:3000
SMOKE_BASE_URL=https://... make smoke   # Run against any URL

# Info
make outputs          # Show all Terraform outputs (URLs, etc.)
make help             # Show all available targets
```

---

## 🔒 Security Notes

- **Never commit** `terraform/terraform.tfvars` — it contains ACR credentials
- **Never commit** `*.tfstate` — it contains sensitive resource IDs
- Service Principal should be scoped to the **specific Resource Group**, not the whole subscription, in production
- Consider enabling **Azure Key Vault** for secret rotation
- ACR admin credentials should be replaced with **Managed Identity** in production

---

## 🧹 Teardown

To destroy all Azure resources:

```bash
make tf-destroy
# Also delete the tfstate storage account if no longer needed:
az group delete -n rg-tfstate --yes
```

---

## 📚 References

- [Azure App Service Deployment Slots](https://learn.microsoft.com/en-us/azure/app-service/deploy-staging-slots)
- [Azure Container Registry](https://learn.microsoft.com/en-us/azure/container-registry/)
- [Terraform azurerm Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [GitHub Actions — azure/login](https://github.com/Azure/login)
- [Azure Managed Grafana](https://learn.microsoft.com/en-us/azure/managed-grafana/)
- [prom-client for Node.js](https://github.com/siimon/prom-client)
