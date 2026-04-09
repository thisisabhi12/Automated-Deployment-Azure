###############################################################################
# terraform/variables.tf
###############################################################################

variable "location" {
  description = "Azure region to deploy all resources into"
  type        = string
  default     = "East US"
}

variable "resource_group_name" {
  description = "Name of the top-level resource group"
  type        = string
  default     = "rg-blue-green-demo"
}

variable "project_name" {
  description = "Short project identifier used in resource names and tags"
  type        = string
  default     = "bgdemo"
}

# ── ACR ───────────────────────────────────────────────────────────────────────
variable "acr_name" {
  description = "Globally unique Azure Container Registry name (only alphanumeric)"
  type        = string
  # Override via terraform.tfvars or -var flag
}

variable "acr_sku" {
  description = "ACR pricing tier: Basic | Standard | Premium"
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku)
    error_message = "acr_sku must be Basic, Standard, or Premium."
  }
}

# ── App Service ───────────────────────────────────────────────────────────────
variable "app_name" {
  description = "Base name for the App Service (must be globally unique)"
  type        = string
}

variable "app_service_sku" {
  description = "App Service Plan SKU — must be Standard or higher to support slots"
  type        = string
  default     = "S1"

  validation {
    condition     = can(regex("^(S|P)[0-9]", var.app_service_sku))
    error_message = "Deployment slots require Standard (S1–S3) or Premium (P1–P3) SKUs."
  }
}
