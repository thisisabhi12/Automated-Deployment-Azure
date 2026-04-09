###############################################################################
# terraform/backend.tf
#
# Stores Terraform state remotely in Azure Blob Storage so the GitHub Actions
# pipeline and local dev machines share the same state.
#
# BEFORE running terraform init:
#   1. Create a storage account and container manually (one-time bootstrap):
#      az group create -n rg-tfstate -l eastus
#      az storage account create -n <UNIQUE_NAME> -g rg-tfstate --sku Standard_LRS
#      az storage container create -n tfstate --account-name <UNIQUE_NAME>
#
#   2. Fill in the values below OR pass them via env vars:
#      ARM_STORAGE_ACCOUNT_NAME, ARM_CONTAINER_NAME, ARM_ACCESS_KEY
###############################################################################

terraform {
  # backend "azurerm" {
  #   resource_group_name  = "rg-tfstate"
  #   storage_account_name = "REPLACE_WITH_YOUR_STORAGE_ACCOUNT"  # must be globally unique
  #   container_name       = "tfstate"
  #   key                  = "blue-green-demo.terraform.tfstate"
  # }
}
