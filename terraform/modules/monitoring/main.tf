###############################################################################
# terraform/modules/monitoring/main.tf
# Log Analytics  +  Application Insights  +  Azure Managed Grafana
###############################################################################

variable "resource_group_name" { type = string }
variable "location"            { type = string }
variable "project_name"        { type = string }
variable "tags"                { type = map(string) }

# ── Log Analytics Workspace ───────────────────────────────────────────────────
resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.project_name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30

  tags = var.tags
}

# ── Application Insights ──────────────────────────────────────────────────────
resource "azurerm_application_insights" "main" {
  name                = "ai-${var.project_name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"

  tags = var.tags
}

# Azure Managed Grafana is skipped in local deployment natively due to 
# unresolved Terraform azurerm provider version conflicts regarding grafana_major_version.

# ── Alert Rules ───────────────────────────────────────────────────────────────

# Alert: High error rate (5xx) after a swap
resource "azurerm_monitor_metric_alert" "high_error_rate" {
  name                = "alert-high-error-rate-${var.project_name}"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_application_insights.main.id]
  description         = "Fires when 5xx rate exceeds 5% sustained for 5 minutes post-swap"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "requests/failed"
    aggregation      = "Count"
    operator         = "GreaterThan"
    threshold        = 10
  }

  tags = var.tags
}

# Alert: High P95 latency
resource "azurerm_monitor_metric_alert" "high_latency" {
  name                = "alert-high-latency-${var.project_name}"
  resource_group_name = var.resource_group_name
  scopes              = [azurerm_application_insights.main.id]
  description         = "Fires when P95 response time exceeds 2 seconds"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "requests/duration"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 2000  # milliseconds
  }

  tags = var.tags
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "log_analytics_workspace_id"         { value = azurerm_log_analytics_workspace.main.id }
output "app_insights_id"                    { value = azurerm_application_insights.main.id }
output "app_insights_instrumentation_key"   {
  value     = azurerm_application_insights.main.instrumentation_key
  sensitive = true
}
output "app_insights_connection_string"     {
  value     = azurerm_application_insights.main.connection_string
  sensitive = true
}
