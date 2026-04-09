###############################################################################
# monitoring/alert-rules.tf
#
# Standalone alert rules module — called after app_service is provisioned.
# These rules watch the production slot's Application Insights for signs of
# trouble in the first 30 minutes after a slot swap.
###############################################################################

terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.100"
    }
  }
}

variable "resource_group_name"  { type = string }
variable "app_insights_id"       { type = string }
variable "action_group_email"    {
  type        = string
  description = "Email address to send alert notifications to"
  default     = ""
}

# ── Action Group (email notifications) ────────────────────────────────────────
resource "azurerm_monitor_action_group" "email" {
  count               = var.action_group_email != "" ? 1 : 0
  name                = "ag-blue-green-alerts"
  resource_group_name = var.resource_group_name
  short_name          = "bg-alerts"

  email_receiver {
    name          = "DevOps Team"
    email_address = var.action_group_email
  }
}

locals {
  action_group_ids = var.action_group_email != "" ? [azurerm_monitor_action_group.email[0].id] : []
}

# ── Alert 1: High 5xx error rate ─────────────────────────────────────────────
resource "azurerm_monitor_metric_alert" "error_rate_critical" {
  name                = "alert-5xx-critical"
  resource_group_name = var.resource_group_name
  scopes              = [var.app_insights_id]
  description         = "CRITICAL: More than 10 failed requests in the last 5 minutes"
  severity            = 1   # Critical
  frequency           = "PT1M"
  window_size         = "PT5M"
  auto_mitigate       = true

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "requests/failed"
    aggregation      = "Count"
    operator         = "GreaterThan"
    threshold        = 10
  }

  dynamic "action" {
    for_each = local.action_group_ids
    content {
      action_group_id = action.value
    }
  }
}

# ── Alert 2: Sustained high latency ──────────────────────────────────────────
resource "azurerm_monitor_metric_alert" "latency_p95" {
  name                = "alert-latency-p95"
  resource_group_name = var.resource_group_name
  scopes              = [var.app_insights_id]
  description         = "WARNING: Average response time exceeds 2000ms for 5 minutes"
  severity            = 2   # Warning
  frequency           = "PT1M"
  window_size         = "PT5M"
  auto_mitigate       = true

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "requests/duration"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 2000
  }

  dynamic "action" {
    for_each = local.action_group_ids
    content {
      action_group_id = action.value
    }
  }
}

# ── Alert 3: Zero requests (app down / traffic not flowing) ───────────────────
resource "azurerm_monitor_metric_alert" "no_traffic" {
  name                = "alert-no-traffic"
  resource_group_name = var.resource_group_name
  scopes              = [var.app_insights_id]
  description         = "WARNING: No incoming requests detected for 10 minutes — app may be down"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT10M"
  auto_mitigate       = true

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "requests/count"
    aggregation      = "Count"
    operator         = "LessThan"
    threshold        = 1
  }

  dynamic "action" {
    for_each = local.action_group_ids
    content {
      action_group_id = action.value
    }
  }
}

# ── Alert 4: Exception spike ──────────────────────────────────────────────────
resource "azurerm_monitor_metric_alert" "exception_spike" {
  name                = "alert-exception-spike"
  resource_group_name = var.resource_group_name
  scopes              = [var.app_insights_id]
  description         = "WARNING: Exception count exceeds 20 in 5 minutes"
  severity            = 2
  frequency           = "PT1M"
  window_size         = "PT5M"
  auto_mitigate       = true

  criteria {
    metric_namespace = "microsoft.insights/components"
    metric_name      = "exceptions/count"
    aggregation      = "Count"
    operator         = "GreaterThan"
    threshold        = 20
  }

  dynamic "action" {
    for_each = local.action_group_ids
    content {
      action_group_id = action.value
    }
  }
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "error_rate_alert_id"  { value = azurerm_monitor_metric_alert.error_rate_critical.id }
output "latency_alert_id"     { value = azurerm_monitor_metric_alert.latency_p95.id }
output "no_traffic_alert_id"  { value = azurerm_monitor_metric_alert.no_traffic.id }
output "exception_alert_id"   { value = azurerm_monitor_metric_alert.exception_spike.id }
