###############################################################################
# terraform/modules/traffic_manager/main.tf
# Azure Traffic Manager — weighted routing between Blue and Green
###############################################################################

variable "resource_group_name" { type = string }
variable "project_name"        { type = string }
variable "blue_fqdn"           { type = string }
variable "green_fqdn"          { type = string }
variable "tags"                { type = map(string) }

# ── Traffic Manager Profile ────────────────────────────────────────────────────
resource "azurerm_traffic_manager_profile" "main" {
  name                   = "tm-${var.project_name}"
  resource_group_name    = var.resource_group_name
  traffic_routing_method = "Weighted"

  dns_config {
    relative_name = "tm-${var.project_name}"
    ttl           = 30  # Low TTL for fast failover
  }

  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 30
    timeout_in_seconds           = 10
    expected_status_code_ranges  = ["200-200"]
  }

  tags = var.tags
}

# ── Blue endpoint (weight=100 by default = production) ────────────────────────
resource "azurerm_traffic_manager_external_endpoint" "blue" {
  name               = "blue"
  profile_id         = azurerm_traffic_manager_profile.main.id
  target             = var.blue_fqdn
  weight             = 100
  endpoint_location  = "East US"   # required for external endpoints
  priority           = 1
}

# ── Green endpoint (weight=0 by default = not receiving traffic) ──────────────
# After smoke tests pass, the GitHub Actions pipeline adjusts weights
# OR the slot swap makes this moot — slot swap re-assigns FQDNs atomically.
resource "azurerm_traffic_manager_external_endpoint" "green" {
  name               = "green"
  profile_id         = azurerm_traffic_manager_profile.main.id
  target             = var.green_fqdn
  weight             = 1
  endpoint_location  = "East US"
  priority           = 2
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "fqdn"       { value = azurerm_traffic_manager_profile.main.fqdn }
output "profile_id" { value = azurerm_traffic_manager_profile.main.id }
