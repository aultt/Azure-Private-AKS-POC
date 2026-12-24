# Offline checks of the cluster itself; the root tests replace this module.
mock_provider "azurerm" {
  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ContainerService/managedClusters/example"
    }
  }
}

variables {
  name                       = "aks-example"
  location                   = "centralus"
  resource_group_name        = "rg-example"
  node_resource_group        = "rg-example-nodes"
  dns_prefix                 = "aks-example"
  private_dns_zone_id        = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/privateDnsZones/privatelink.centralus.azmk8s.io"
  cluster_identity_id        = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ManagedIdentity/userAssignedIdentities/example"
  node_subnet_id             = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/example/subnets/nodes"
  api_server_subnet_id       = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/example/subnets/apiserver"
  disk_encryption_set_id     = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Compute/diskEncryptionSets/example"
  kms_key_id                 = "https://example.vault.azure.net/keys/example/00000000000000000000000000000000"
  log_analytics_workspace_id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.OperationalInsights/workspaces/example"
}

run "private_and_entra_only" {
  command = plan

  assert {
    condition     = azurerm_kubernetes_cluster.this.private_cluster_enabled && !azurerm_kubernetes_cluster.this.private_cluster_public_fqdn_enabled
    error_message = "The API server must be private with no public FQDN."
  }
  assert {
    condition     = azurerm_kubernetes_cluster.this.local_account_disabled
    error_message = "Local accounts must be disabled."
  }
  assert {
    condition     = azurerm_kubernetes_cluster.this.key_management_service[0].key_vault_network_access == "Private"
    error_message = "etcd encryption must use the private Key Vault."
  }
}

run "without_user_pool" {
  command = plan
  variables { enable_user_pool = false }

  assert {
    condition     = length(azurerm_kubernetes_cluster_node_pool.user) == 0
    error_message = "enable_user_pool = false should create no user pool."
  }
}
