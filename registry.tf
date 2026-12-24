# Premium registry: private endpoint only, encrypted with a customer-managed key.

module "acr" {
  source                 = "./modules/private-acr"
  name                   = local.acr_name
  location               = var.location
  resource_group_name    = module.resource_group.name
  cmk_identity_id        = azurerm_user_assigned_identity.cmk.id
  cmk_identity_client_id = azurerm_user_assigned_identity.cmk.client_id
  cmk_key_id             = azurerm_key_vault_key.acr.versionless_id
  tags                   = var.tags

  depends_on = [azurerm_key_vault_access_policy.cmk]
}

resource "azurerm_private_dns_zone" "acr" {
  name                = "privatelink.azurecr.io"
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "acr_hub" {
  name                  = "link-acr-hub"
  resource_group_name   = module.resource_group.name
  private_dns_zone_name = azurerm_private_dns_zone.acr.name
  virtual_network_id    = data.azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "acr_spoke" {
  name                  = "link-acr-spoke"
  resource_group_name   = module.resource_group.name
  private_dns_zone_name = azurerm_private_dns_zone.acr.name
  virtual_network_id    = module.spoke_vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

module "acr_private_endpoint" {
  source               = "./modules/private-endpoint"
  name                 = "pe-${local.acr_name}"
  location             = var.location
  resource_group_name  = module.resource_group.name
  subnet_id            = module.spoke_vnet.subnet_ids[local.pl_subnet_key]
  target_resource_id   = module.acr.id
  subresource_name     = "registry"
  private_dns_zone_ids = [azurerm_private_dns_zone.acr.id]
  tags                 = var.tags

  depends_on = [
    azurerm_private_dns_zone_virtual_network_link.acr_hub,
    azurerm_private_dns_zone_virtual_network_link.acr_spoke,
  ]
}
