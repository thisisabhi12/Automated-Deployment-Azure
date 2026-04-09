###############################################################################
# terraform/modules/acr/main.tf
# Azure Container Registry
###############################################################################

variable "resource_group_name" { type = string }
variable "location"            { type = string }
variable "acr_name"            { type = string }
variable "acr_sku"             { type = string }
variable "tags"                { type = map(string) }

resource "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.acr_sku
  admin_enabled       = true   # enables username/password auth for App Service pull

  tags = var.tags
}

# ── Outputs ────────────────────────────────────────────────────────────────────
output "login_server"   { value = azurerm_container_registry.acr.login_server }
output "admin_username" {
  value     = azurerm_container_registry.acr.admin_username
  sensitive = true
}
output "admin_password" {
  value     = azurerm_container_registry.acr.admin_password
  sensitive = true
}
output "acr_id" { value = azurerm_container_registry.acr.id }
