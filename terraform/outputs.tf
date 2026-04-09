###############################################################################
# terraform/outputs.tf
###############################################################################

output "resource_group_name" {
  description = "Resource group containing all project resources"
  value       = azurerm_resource_group.main.name
}

output "acr_login_server" {
  description = "ACR login server URL (e.g. myacr.azurecr.io)"
  value       = module.acr.login_server
}

output "acr_admin_username" {
  description = "ACR admin username"
  value       = module.acr.admin_username
  sensitive   = true
}

output "acr_admin_password" {
  description = "ACR admin password"
  value       = module.acr.admin_password
  sensitive   = true
}

output "blue_app_url" {
  description = "Production (Blue) App Service URL"
  value       = "https://${module.app_service.blue_default_hostname}"
}

output "green_app_url" {
  description = "Staging (Green) slot URL"
  value       = "https://${module.app_service.green_default_hostname}"
}

output "traffic_manager_fqdn" {
  description = "Traffic Manager DNS name (points at Blue by default)"
  value       = module.traffic_manager.fqdn
}



output "app_insights_connection_string" {
  description = "Application Insights connection string (for local testing)"
  value       = module.monitoring.app_insights_connection_string
  sensitive   = true
}
