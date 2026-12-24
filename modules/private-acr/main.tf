# Premium Azure Container Registry, private-only, encrypted with a customer-
# managed key (CMK). The CMK is wrapped/unwrapped by a user-assigned identity
# that must already hold Get/WrapKey/UnwrapKey on var.cmk_key_id at create time
# (ACR reads the key during provisioning). The private endpoint + DNS are wired
# by the caller using the private-endpoint module.
resource "azurerm_container_registry" "this" {
  name                          = var.name
  resource_group_name           = var.resource_group_name
  location                      = var.location
  sku                           = "Premium"
  admin_enabled                 = false
  public_network_access_enabled = false
  network_rule_bypass_option    = "AzureServices"
  zone_redundancy_enabled       = var.zone_redundancy_enabled
  tags                          = var.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [var.cmk_identity_id]
  }

  dynamic "encryption" {
    for_each = var.cmk_key_id != "" ? [1] : []
    content {
      key_vault_key_id   = var.cmk_key_id
      identity_client_id = var.cmk_identity_client_id
    }
  }
}
