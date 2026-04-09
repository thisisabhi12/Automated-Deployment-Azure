###############################################################################
# terraform/modules/app_service/main.tf
# App Service Plan  +  Blue (production) App  +  Green (staging) Slot
###############################################################################

variable "resource_group_name" {
  type = string
}
variable "location" {
  type = string
}
variable "app_name" {
  type = string
}
variable "app_service_sku" {
  type = string
}
variable "acr_login_server" {
  type = string
}
variable "acr_admin_username" {
  type      = string
  sensitive = true
}
variable "acr_admin_password" {
  type      = string
  sensitive = true
}
variable "app_insights_conn_string" {
  type      = string
  sensitive = true
}
variable "app_insights_key" {
  type      = string
  sensitive = true
}
variable "tags" {
  type = map(string)
}

# ── App Service Plan ───────────────────────────────────────────────────────────
resource "azurerm_service_plan" "main" {
  name                = "asp-${var.app_name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  os_type             = "Linux"
  sku_name            = var.app_service_sku      # S1 or higher for slots

  tags = var.tags
}

# ── Blue slot (= production / main site) ──────────────────────────────────────
resource "azurerm_linux_web_app" "blue" {
  name                = var.app_name
  resource_group_name = var.resource_group_name
  location            = var.location
  service_plan_id     = azurerm_service_plan.main.id

  # Pull image from ACR
  site_config {
    always_on = true

    application_stack {
      docker_image_name   = "${var.acr_login_server}/blue-green-app:latest"
      docker_registry_url = "https://${var.acr_login_server}"
      docker_registry_username = var.acr_admin_username
      docker_registry_password = var.acr_admin_password
    }

    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 5
  }

  app_settings = {
    # Identify which slot is active
    APP_COLOR   = "blue"
    APP_VERSION = "latest"

    # Application Insights
    APPLICATIONINSIGHTS_CONNECTION_STRING        = var.app_insights_conn_string
    APPINSIGHTS_INSTRUMENTATIONKEY               = var.app_insights_key
    ApplicationInsightsAgent_EXTENSION_VERSION   = "~3"

    # Logging
    WEBSITES_ENABLE_APP_SERVICE_STORAGE = "false"
    DOCKER_ENABLE_CI                    = "true"
  }

  # Preserve these settings during slot swap (they are slot-sticky)
  sticky_settings {
    app_setting_names = ["APP_COLOR", "APPLICATIONINSIGHTS_CONNECTION_STRING", "APPINSIGHTS_INSTRUMENTATIONKEY"]
  }

  logs {
    http_logs {
      file_system {
        retention_in_days = 7
        retention_in_mb   = 35
      }
    }
  }

  tags = var.tags
}

# ── Green slot (= staging) ────────────────────────────────────────────────────
resource "azurerm_linux_web_app_slot" "green" {
  name           = "green"
  app_service_id = azurerm_linux_web_app.blue.id

  site_config {
    always_on = true

    application_stack {
      docker_image_name   = "${var.acr_login_server}/blue-green-app:latest"
      docker_registry_url = "https://${var.acr_login_server}"
      docker_registry_username = var.acr_admin_username
      docker_registry_password = var.acr_admin_password
    }

    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 5
  }

  app_settings = {
    APP_COLOR   = "green"
    APP_VERSION = "latest"

    APPLICATIONINSIGHTS_CONNECTION_STRING       = var.app_insights_conn_string
    APPINSIGHTS_INSTRUMENTATIONKEY              = var.app_insights_key
    ApplicationInsightsAgent_EXTENSION_VERSION  = "~3"

    WEBSITES_ENABLE_APP_SERVICE_STORAGE = "false"
    DOCKER_ENABLE_CI                    = "true"
  }

  tags = var.tags
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "blue_default_hostname"  { value = azurerm_linux_web_app.blue.default_hostname }
output "green_default_hostname" { value = azurerm_linux_web_app_slot.green.default_hostname }
output "app_service_plan_id"    { value = azurerm_service_plan.main.id }
output "app_service_id"         { value = azurerm_linux_web_app.blue.id }
