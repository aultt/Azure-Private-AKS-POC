module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.4.0"

  name     = var.name
  location = var.location
  tags     = var.tags

  # Azure Verified Modules report usage to Microsoft unless this is false.
  enable_telemetry = false
}
