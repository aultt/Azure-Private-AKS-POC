# Offline: every provider is mocked, so no credentials or Azure calls are needed.
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-4000-8000-000000000001"
      object_id = "00000000-0000-4000-8000-000000000002"
    }
  }
  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ManagedIdentity/userAssignedIdentities/example"
      principal_id = "00000000-0000-4000-8000-000000000004"
      client_id    = "00000000-0000-4000-8000-000000000005"
    }
  }
  mock_resource "azurerm_key_vault" {
    defaults = {
      id        = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.KeyVault/vaults/example"
      vault_uri = "https://example.vault.azure.net/"
    }
  }
  mock_resource "azurerm_key_vault_key" {
    defaults = {
      id             = "https://example.vault.azure.net/keys/example/00000000000000000000000000000000"
      versionless_id = "https://example.vault.azure.net/keys/example"
    }
  }
  mock_resource "azurerm_public_ip" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/publicIPAddresses/example"
    }
  }
  mock_resource "azurerm_nat_gateway" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/natGateways/example"
    }
  }
  mock_resource "azurerm_route_table" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/routeTables/example"
    }
  }
  mock_resource "azurerm_firewall_policy" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/firewallPolicies/example"
    }
  }
  mock_resource "azurerm_private_dns_zone" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/privateDnsZones/example"
    }
  }
  mock_resource "azurerm_disk_encryption_set" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Compute/diskEncryptionSets/example"
    }
  }
  mock_resource "azurerm_container_registry" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ContainerRegistry/registries/example"
    }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.OperationalInsights/workspaces/example"
    }
  }
  mock_resource "azurerm_monitor_private_link_scope" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Insights/privateLinkScopes/example"
    }
  }
  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ContainerService/managedClusters/example"
    }
  }
}

mock_provider "azurerm" {
  alias = "hub"
  mock_data "azurerm_virtual_network" {
    defaults = {
      id       = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/hub"
      location = "eastus"
    }
  }
  mock_data "azurerm_subnet" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/hub/subnets/snet-privatelink"
    }
  }
  mock_data "azurerm_private_dns_zone" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net"
    }
  }
}

mock_provider "azapi" {
  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/example"
    }
  }
}
mock_provider "random" {
  mock_resource "random_id" {
    defaults = { hex = "a1b2c3" }
  }
}
mock_provider "time" {}

# Every subnet gets this ID. Azure Firewall checks the subnet name in it.
override_resource {
  target = module.spoke_vnet.module.virtual_network.module.subnet.azapi_resource.subnet
  values = {
    id = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.Network/virtualNetworks/example/subnets/AzureFirewallSubnet"
  }
}

override_module {
  target = module.aks
  outputs = {
    id                         = "/subscriptions/00000000-0000-4000-8000-000000000003/resourceGroups/rg-example/providers/Microsoft.ContainerService/managedClusters/example"
    name                       = "aks-example"
    node_resource_group        = "rg-example-nodes"
    private_fqdn               = "example.privatelink.centralus.azmk8s.io"
    oidc_issuer_url            = "https://example.com/oidc"
    kubelet_identity_object_id = "00000000-0000-4000-8000-000000000006"
    kubelet_identity_client_id = "00000000-0000-4000-8000-000000000007"
  }
}

variables {
  hub_resource_group_name = "rg-hub"
  hub_vnet_name           = "vnet-hub"
}

run "defaults" {
  command = plan

  assert {
    condition     = output.outbound_type == "userDefinedRouting" && length(azurerm_firewall.aks) == 1 && length(azurerm_nat_gateway.aks) == 0
    error_message = "Defaults should send egress through the firewall only."
  }
  assert {
    condition     = !azurerm_key_vault.aks.public_network_access_enabled && azurerm_key_vault.aks.purge_protection_enabled
    error_message = "The Key Vault must be private and purge-protected."
  }
  assert {
    condition     = !azurerm_log_analytics_workspace.aks.internet_ingestion_enabled && length(azurerm_private_dns_zone.monitor) == 5
    error_message = "Log ingestion should be private by default."
  }
}

# Applies against the mocks, so values unknown at plan time are checked too.
run "full_graph_with_mocks" {
  command = apply

  assert {
    condition     = length(azurerm_key_vault.aks.name) <= 24 && can(regex("^[a-z0-9]{5,50}$", local.acr_name))
    error_message = "Generated global names must fit Azure's limits."
  }
}

run "nat_gateway_egress" {
  command = plan
  variables { enable_firewall = false }

  assert {
    condition     = output.outbound_type == "userAssignedNATGateway" && length(azurerm_firewall.aks) == 0 && length(azurerm_nat_gateway.aks) == 1
    error_message = "enable_firewall = false should use the NAT gateway only."
  }
}

run "without_ampls" {
  command = plan
  variables { enable_ampls = false }

  assert {
    condition     = length(module.ampls_private_endpoint) == 0 && azurerm_log_analytics_workspace.aks.internet_ingestion_enabled
    error_message = "Without AMPLS, ingestion must use the public endpoint."
  }
}

run "hub_gateway_and_static_ip" {
  command = plan
  variables {
    use_hub_gateway     = true
    keyvault_private_ip = "10.0.3.10"
  }

  assert {
    condition     = azurerm_virtual_network_peering.hub_to_spoke.allow_gateway_transit && azurerm_virtual_network_peering.spoke_to_hub.use_remote_gateways
    error_message = "use_hub_gateway should set both sides of the peering."
  }
}

run "rejects_long_name_prefix" {
  command = plan
  variables { name_prefix = "waytoolongprefix" }
  expect_failures = [var.name_prefix]
}

run "rejects_small_subnets" {
  command = plan
  variables {
    apiserver_subnet_prefix = "10.100.17.0/29"
    firewall_subnet_prefix  = "10.100.18.0/27"
  }
  expect_failures = [var.apiserver_subnet_prefix, var.firewall_subnet_prefix]
}
