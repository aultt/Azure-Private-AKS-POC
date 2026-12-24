# Private AKS cluster: no public API server, registry or Key Vault endpoint, and
# customer-managed keys for node disks, etcd and the container registry. Deployed
# as a spoke of a hub VNet that already exists.

data "azurerm_client_config" "current" {}

# Key Vault and ACR names are global, and a purge-protected vault keeps its name
# reserved after deletion, so both get a random suffix.
resource "random_id" "suffix" {
  byte_length = 3
}

locals {
  name = "${var.name_prefix}-${var.location}"

  loc_abbr = {
    centralus = "cus"
    eastus    = "eus"
    eastus2   = "eus2"
    westus2   = "wus2"
    westus3   = "wus3"
  }
  loc = lookup(local.loc_abbr, var.location, substr(var.location, 0, 4))

  kv_name      = "kv-${var.name_prefix}-${local.loc}-${random_id.suffix.hex}"
  acr_name     = "acr${var.name_prefix}${local.loc}${random_id.suffix.hex}"
  cluster_name = "aks-${local.name}"

  node_subnet_key      = "snet-aks-nodes"
  pl_subnet_key        = "snet-aks-privatelink"
  apiserver_subnet_key = "snet-aks-apiserver"
  fw_subnet_key        = "AzureFirewallSubnet"
}

module "resource_group" {
  source   = "./modules/resource-group"
  name     = "rg-${local.name}"
  location = var.location
  tags     = var.tags
}

# ── Managed identities ───────────────────────────────────────────────────────

# Used by the Disk Encryption Set and ACR to wrap and unwrap their keys.
resource "azurerm_user_assigned_identity" "cmk" {
  name                = "id-cmk-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

# AKS control plane.
resource "azurerm_user_assigned_identity" "cluster" {
  name                = "id-cluster-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

# ── Role assignments the control plane needs before the cluster exists ───────

resource "azurerm_role_assignment" "aks_network" {
  count                = var.create_role_assignments ? 1 : 0
  scope                = module.spoke_vnet.vnet_id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
}

resource "azurerm_role_assignment" "aks_dns" {
  count                = var.create_role_assignments ? 1 : 0
  scope                = azurerm_private_dns_zone.aks.id
  role_definition_name = "Private DNS Zone Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
}

# With key_vault_network_access = "Private", AKS creates its own private endpoint
# to the KMS vault and must be able to approve that connection.
resource "azurerm_role_assignment" "aks_kv_contributor" {
  count                = var.create_role_assignments ? 1 : 0
  scope                = azurerm_key_vault.aks.id
  role_definition_name = "Key Vault Contributor"
  principal_id         = azurerm_user_assigned_identity.cluster.principal_id
}

# ── Cluster ──────────────────────────────────────────────────────────────────

module "aks" {
  source              = "./modules/private-aks"
  name                = local.cluster_name
  location            = var.location
  resource_group_name = module.resource_group.name
  node_resource_group = "rg-${local.name}-nodes"
  dns_prefix          = local.cluster_name
  kubernetes_version  = var.kubernetes_version

  private_dns_zone_id    = azurerm_private_dns_zone.aks.id
  cluster_identity_id    = azurerm_user_assigned_identity.cluster.id
  node_subnet_id         = module.spoke_vnet.subnet_ids[local.node_subnet_key]
  api_server_subnet_id   = module.spoke_vnet.subnet_ids[local.apiserver_subnet_key]
  disk_encryption_set_id = module.disk_encryption_set.id
  # AKS KMS needs a versioned key ID, unlike the Disk Encryption Set and ACR.
  kms_key_id                 = azurerm_key_vault_key.kms.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.aks.id
  admin_group_object_ids     = var.admin_group_object_ids
  outbound_type              = var.enable_firewall ? "userDefinedRouting" : "userAssignedNATGateway"
  enable_user_pool           = var.enable_user_pool
  system_node_pool           = { zones = var.availability_zones }
  user_node_pool             = { zones = var.availability_zones }
  tags                       = var.tags

  depends_on = [
    azurerm_role_assignment.aks_network,
    azurerm_role_assignment.aks_dns,
    azurerm_role_assignment.aks_kv_contributor,
    azurerm_key_vault_access_policy.cluster_kms,
    azurerm_private_dns_zone_virtual_network_link.aks_hub,
    azurerm_private_dns_zone_virtual_network_link.aks_spoke,
    # Nodes need working egress to bootstrap.
    azurerm_route.default_to_firewall,
    azurerm_firewall_policy_rule_collection_group.aks,
    azurerm_nat_gateway_public_ip_association.aks,
  ]
}

# Nodes pull images from the private registry with the kubelet identity.
resource "azurerm_role_assignment" "kubelet_acrpull" {
  count                = var.create_role_assignments ? 1 : 0
  scope                = module.acr.id
  role_definition_name = "AcrPull"
  principal_id         = module.aks.kubelet_identity_object_id
}
