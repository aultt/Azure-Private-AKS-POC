# Log Analytics, and an Azure Monitor Private Link Scope for private ingestion.

locals {
  monitor_zones = var.enable_ampls ? toset([
    "privatelink.monitor.azure.com",
    "privatelink.oms.opinsights.azure.com",
    "privatelink.ods.opinsights.azure.com",
    "privatelink.agentsvc.azure-automation.net",
    "privatelink.blob.core.windows.net",
  ]) : toset([])
}

resource "azurerm_log_analytics_workspace" "aks" {
  name                       = "log-${local.name}"
  location                   = var.location
  resource_group_name        = module.resource_group.name
  sku                        = "PerGB2018"
  retention_in_days          = 30
  internet_ingestion_enabled = !var.enable_ampls
  internet_query_enabled     = true # queries still need Entra ID access
  tags                       = var.tags
}

resource "azurerm_monitor_private_link_scope" "aks" {
  count                 = var.enable_ampls ? 1 : 0
  name                  = "ampls-${local.name}"
  resource_group_name   = module.resource_group.name
  ingestion_access_mode = "PrivateOnly"
  query_access_mode     = "Open"
  tags                  = var.tags
}

resource "azurerm_monitor_private_link_scoped_service" "law" {
  count               = var.enable_ampls ? 1 : 0
  name                = "amplss-log-analytics"
  resource_group_name = module.resource_group.name
  scope_name          = azurerm_monitor_private_link_scope.aks[0].name
  linked_resource_id  = azurerm_log_analytics_workspace.aks.id
}

resource "azurerm_private_dns_zone" "monitor" {
  for_each            = local.monitor_zones
  name                = each.value
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "monitor_spoke" {
  for_each              = local.monitor_zones
  name                  = "link-${replace(each.value, ".", "-")}-spoke"
  resource_group_name   = module.resource_group.name
  private_dns_zone_name = azurerm_private_dns_zone.monitor[each.value].name
  virtual_network_id    = module.spoke_vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

module "ampls_private_endpoint" {
  count                = var.enable_ampls ? 1 : 0
  source               = "./modules/private-endpoint"
  name                 = "pe-ampls-${local.name}"
  location             = var.location
  resource_group_name  = module.resource_group.name
  subnet_id            = module.spoke_vnet.subnet_ids[local.pl_subnet_key]
  target_resource_id   = azurerm_monitor_private_link_scope.aks[0].id
  subresource_name     = "azuremonitor"
  private_dns_zone_ids = [for zone in azurerm_private_dns_zone.monitor : zone.id]
  tags                 = var.tags

  depends_on = [
    azurerm_private_dns_zone_virtual_network_link.monitor_spoke,
    azurerm_monitor_private_link_scoped_service.law,
  ]
}
