# Private Key Vault and the three customer-managed keys. Access-policy mode keeps
# key access independent of role assignments.

resource "azurerm_key_vault" "aks" {
  name                       = local.kv_name
  location                   = var.location
  resource_group_name        = module.resource_group.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = true # required for customer-managed keys
  rbac_authorization_enabled = false

  public_network_access_enabled = false
  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  tags = var.tags
}

# The identity running OpenTofu creates and manages the keys.
resource "azurerm_key_vault_access_policy" "deployer" {
  key_vault_id = azurerm_key_vault.aks.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id

  key_permissions = [
    "Create", "Get", "List", "Update", "Import", "Delete",
    "Recover", "Purge", "GetRotationPolicy", "SetRotationPolicy",
  ]
}

resource "azurerm_key_vault_access_policy" "cmk" {
  key_vault_id = azurerm_key_vault.aks.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_user_assigned_identity.cmk.principal_id

  key_permissions = ["Get", "WrapKey", "UnwrapKey"]
}

resource "azurerm_key_vault_access_policy" "cluster_kms" {
  key_vault_id = azurerm_key_vault.aks.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_user_assigned_identity.cluster.principal_id

  key_permissions = ["Get", "Encrypt", "Decrypt", "WrapKey", "UnwrapKey"]
}

# ── Private endpoint, in the hub ─────────────────────────────────────────────
# Keys are created over the vault's data plane, so the endpoint sits in the hub
# where the machine running OpenTofu can reach it. The hub owns the shared DNS
# zone; this stack only links the spoke to it.

data "azurerm_private_dns_zone" "keyvault" {
  provider            = azurerm.hub
  name                = "privatelink.vaultcore.azure.net"
  resource_group_name = var.hub_resource_group_name
}

resource "azurerm_private_dns_zone_virtual_network_link" "keyvault_spoke" {
  provider              = azurerm.hub
  name                  = "link-kv-${local.name}"
  resource_group_name   = var.hub_resource_group_name
  private_dns_zone_name = data.azurerm_private_dns_zone.keyvault.name
  virtual_network_id    = module.spoke_vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}

module "keyvault_private_endpoint" {
  source                = "./modules/private-endpoint"
  providers             = { azurerm = azurerm.hub }
  name                  = "pe-${local.kv_name}"
  location              = data.azurerm_virtual_network.hub.location # must match the subnet's region
  resource_group_name   = var.hub_resource_group_name
  subnet_id             = data.azurerm_subnet.hub_privatelink.id
  target_resource_id    = azurerm_key_vault.aks.id
  subresource_name      = "vault"
  private_ip_address    = var.keyvault_private_ip
  ip_config_member_name = "default"
  private_dns_zone_ids  = [data.azurerm_private_dns_zone.keyvault.id]
  tags                  = var.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.keyvault_spoke]
}

# Let the DNS record settle before the first data-plane call.
resource "time_sleep" "wait_kv_private_dns" {
  depends_on      = [module.keyvault_private_endpoint]
  create_duration = "60s"
}

# ── Customer-managed keys ────────────────────────────────────────────────────

resource "azurerm_key_vault_key" "disk" {
  name         = "aks-disk-cmk"
  key_vault_id = azurerm_key_vault.aks.id
  key_type     = "RSA"
  key_size     = 3072
  key_opts     = ["wrapKey", "unwrapKey"]
  tags         = var.tags

  depends_on = [azurerm_key_vault_access_policy.deployer, time_sleep.wait_kv_private_dns]
}

resource "azurerm_key_vault_key" "kms" {
  name         = "aks-etcd-kms"
  key_vault_id = azurerm_key_vault.aks.id
  key_type     = "RSA"
  key_size     = 3072
  key_opts     = ["wrapKey", "unwrapKey", "encrypt", "decrypt"]
  tags         = var.tags

  depends_on = [azurerm_key_vault_access_policy.deployer, time_sleep.wait_kv_private_dns]
}

resource "azurerm_key_vault_key" "acr" {
  name         = "aks-acr-cmk"
  key_vault_id = azurerm_key_vault.aks.id
  key_type     = "RSA"
  key_size     = 3072
  key_opts     = ["wrapKey", "unwrapKey"]
  tags         = var.tags

  depends_on = [azurerm_key_vault_access_policy.deployer, time_sleep.wait_kv_private_dns]
}

# Encrypts node OS and data disks.
module "disk_encryption_set" {
  source              = "./modules/disk-encryption-set"
  name                = "des-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  key_vault_key_id    = azurerm_key_vault_key.disk.versionless_id
  identity_type       = "UserAssigned"
  identity_ids        = [azurerm_user_assigned_identity.cmk.id]
  tags                = var.tags

  depends_on = [azurerm_key_vault_access_policy.cmk]
}
