###############################################################################
# terraform/main.tf
# Root module — wires together ACR, App Service, Traffic Manager, Monitoring
###############################################################################

terraform {
  required_version = ">= 1.7.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.100"
    }
    azapi = {
      source  = "azure/azapi"
      version = "~> 1.13"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

# ── Resource Group ─────────────────────────────────────────────────────────────
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location

  tags = local.common_tags
}

# ── Common tags ────────────────────────────────────────────────────────────────
locals {
  common_tags = {
    project     = var.project_name
    environment = "blue-green"
    managed_by  = "terraform"
  }
}

# ── ACR ───────────────────────────────────────────────────────────────────────
module "acr" {
  source              = "./modules/acr"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  acr_name            = var.acr_name
  acr_sku             = var.acr_sku
  tags                = local.common_tags
}

# ── Monitoring (Log Analytics + App Insights + Grafana) ───────────────────────
module "monitoring" {
  source              = "./modules/monitoring"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  project_name        = var.project_name
  tags                = local.common_tags
}

# ── App Service (Blue + Green slots) ──────────────────────────────────────────
module "app_service" {
  source                   = "./modules/app_service"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  app_name                 = var.app_name
  app_service_sku          = var.app_service_sku
  acr_login_server         = module.acr.login_server
  acr_admin_username       = module.acr.admin_username
  acr_admin_password       = module.acr.admin_password
  app_insights_conn_string = module.monitoring.app_insights_connection_string
  app_insights_key         = module.monitoring.app_insights_instrumentation_key
  tags                     = local.common_tags

  depends_on = [module.acr, module.monitoring]
}

# ── Traffic Manager ────────────────────────────────────────────────────────────
module "traffic_manager" {
  source              = "./modules/traffic_manager"
  resource_group_name = azurerm_resource_group.main.name
  project_name        = var.project_name
  blue_fqdn           = module.app_service.blue_default_hostname
  green_fqdn          = module.app_service.green_default_hostname
  tags                = local.common_tags

  depends_on = [module.app_service]
}
