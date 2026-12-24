# Disk Encryption Set backing AKS node OS/data disk CMK. The identity granted
# here must hold Get/WrapKey/UnwrapKey on var.key_vault_key_id (done by the
# caller via a Key Vault access policy or RBAC role assignment) before any disk
# actually uses the set.
resource "azurerm_disk_encryption_set" "this" {
  name                      = var.name
  location                  = var.location
  resource_group_name       = var.resource_group_name
  key_vault_key_id          = var.key_vault_key_id
  auto_key_rotation_enabled = var.auto_key_rotation_enabled
  encryption_type           = var.encryption_type
  tags                      = var.tags

  identity {
    type         = var.identity_type
    identity_ids = var.identity_type == "UserAssigned" ? var.identity_ids : null
  }
}
