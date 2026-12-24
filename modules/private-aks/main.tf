# Private AKS cluster:
#   * private_cluster_enabled — API server has NO public FQDN/endpoint; reachable
#     only via the private endpoint AKS creates in a BYO private DNS zone.
#   * CMK everywhere — node OS/data disks via disk_encryption_set_id, and etcd
#     (Kubernetes Secrets at rest) via key_management_service (KMS).
#   * Entra-only — local accounts disabled, Azure RBAC for Kubernetes.
#   * Cilium dataplane on Azure CNI Overlay, workload identity + OIDC issuer.
# The control-plane identity, DES, KMS key access, private DNS zone and subnet
# role assignments are all provisioned by the caller and passed in.
resource "azurerm_kubernetes_cluster" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  node_resource_group = var.node_resource_group
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.sku_tier
  tags                = var.tags

  dns_prefix_private_cluster = var.dns_prefix

  private_cluster_enabled             = true
  private_cluster_public_fqdn_enabled = false
  private_dns_zone_id                 = var.private_dns_zone_id

  local_account_disabled       = true
  azure_policy_enabled         = true
  oidc_issuer_enabled          = true
  workload_identity_enabled    = true
  image_cleaner_enabled        = true
  image_cleaner_interval_hours = 168
  automatic_upgrade_channel    = var.automatic_upgrade_channel
  node_os_upgrade_channel      = var.node_os_upgrade_channel
  disk_encryption_set_id       = var.disk_encryption_set_id

  default_node_pool {
    name                         = var.system_node_pool.name
    vm_size                      = var.system_node_pool.vm_size
    vnet_subnet_id               = var.node_subnet_id
    zones                        = var.system_node_pool.zones
    only_critical_addons_enabled = true
    orchestrator_version         = var.kubernetes_version
    os_sku                       = var.system_node_pool.os_sku
    auto_scaling_enabled         = true
    min_count                    = var.system_node_pool.min_count
    max_count                    = var.system_node_pool.max_count
    max_pods                     = var.max_pods
    temporary_name_for_rotation  = "systmp"

    upgrade_settings {
      max_surge = "33%"
    }
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [var.cluster_identity_id]
  }

  # API Server VNet Integration — required by Azure when KMS uses a PRIVATE Key
  # Vault ("Vnet integration should be enabled when KeyVault network access is
  # Private"). Injects the API server into a delegated subnet.
  api_server_access_profile {
    virtual_network_integration_enabled = true
    subnet_id                           = var.api_server_subnet_id
  }

  key_management_service {
    key_vault_key_id         = var.kms_key_id
    key_vault_network_access = "Private"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "cilium"
    network_data_plane  = "cilium"
    load_balancer_sku   = "standard"
    outbound_type       = var.outbound_type
    service_cidr        = var.service_cidr
    dns_service_ip      = var.dns_service_ip
    pod_cidr            = var.pod_cidr
  }

  azure_active_directory_role_based_access_control {
    azure_rbac_enabled     = true
    admin_group_object_ids = var.admin_group_object_ids
  }

  key_vault_secrets_provider {
    secret_rotation_enabled = true
  }

  oms_agent {
    log_analytics_workspace_id      = var.log_analytics_workspace_id
    msi_auth_for_monitoring_enabled = true
  }

  microsoft_defender {
    log_analytics_workspace_id = var.log_analytics_workspace_id
  }

  lifecycle {
    # AKS bumps the patch version via automatic_upgrade_channel; ignore so
    # Terraform doesn't fight the managed upgrader on every plan.
    ignore_changes = [kubernetes_version, default_node_pool[0].orchestrator_version]
  }
}

# Optional user (workload) node pool — kept separate from the tainted system pool.
resource "azurerm_kubernetes_cluster_node_pool" "user" {
  count = var.enable_user_pool ? 1 : 0

  name                  = var.user_node_pool.name
  kubernetes_cluster_id = azurerm_kubernetes_cluster.this.id
  vm_size               = var.user_node_pool.vm_size
  vnet_subnet_id        = var.node_subnet_id
  zones                 = var.user_node_pool.zones
  os_sku                = var.user_node_pool.os_sku
  orchestrator_version  = var.kubernetes_version
  auto_scaling_enabled  = true
  min_count             = var.user_node_pool.min_count
  max_count             = var.user_node_pool.max_count
  max_pods              = var.max_pods
  mode                  = "User"
  tags                  = var.tags

  upgrade_settings {
    max_surge = "33%"
  }

  lifecycle {
    ignore_changes = [orchestrator_version]
  }
}
