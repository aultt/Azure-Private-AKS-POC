# Spoke VNet, hub peering, and egress through Azure Firewall or a NAT gateway.

data "azurerm_virtual_network" "hub" {
  provider            = azurerm.hub
  name                = var.hub_vnet_name
  resource_group_name = var.hub_resource_group_name
}

data "azurerm_subnet" "hub_privatelink" {
  provider             = azurerm.hub
  name                 = var.hub_privatelink_subnet_name
  virtual_network_name = var.hub_vnet_name
  resource_group_name  = var.hub_resource_group_name
}

module "nsg_nodes" {
  source              = "./modules/nsg"
  name                = "nsg-nodes-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

module "nsg_privatelink" {
  source              = "./modules/nsg"
  name                = "nsg-privatelink-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

module "spoke_vnet" {
  source              = "./modules/vnet"
  name                = "vnet-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  address_space       = var.spoke_address_space
  dns_servers         = { dns_servers = [] } # Azure-provided DNS
  tags                = var.tags

  subnets = merge({
    (local.node_subnet_key) = {
      name                   = local.node_subnet_key
      address_prefix         = var.node_subnet_prefix
      network_security_group = { id = module.nsg_nodes.id }
      nat_gateway            = var.enable_firewall ? null : { id = azurerm_nat_gateway.aks[0].id }
      route_table            = var.enable_firewall ? { id = azurerm_route_table.egress[0].id } : null
    }
    (local.pl_subnet_key) = {
      name                   = local.pl_subnet_key
      address_prefix         = var.privatelink_subnet_prefix
      network_security_group = { id = module.nsg_privatelink.id }
    }
    (local.apiserver_subnet_key) = {
      name           = local.apiserver_subnet_key
      address_prefix = var.apiserver_subnet_prefix
      delegation = [{
        name               = "aks-apiserver"
        service_delegation = { name = "Microsoft.ContainerService/managedClusters" }
      }]
    }
    }, var.enable_firewall ? {
    (local.fw_subnet_key) = {
      name           = local.fw_subnet_key
      address_prefix = var.firewall_subnet_prefix
    }
  } : {})
}

# ── Peering ──────────────────────────────────────────────────────────────────

resource "azurerm_virtual_network_peering" "hub_to_spoke" {
  provider                     = azurerm.hub
  name                         = "peer-hub-to-${local.name}"
  resource_group_name          = var.hub_resource_group_name
  virtual_network_name         = var.hub_vnet_name
  remote_virtual_network_id    = module.spoke_vnet.vnet_id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  allow_gateway_transit        = var.use_hub_gateway
}

resource "azurerm_virtual_network_peering" "spoke_to_hub" {
  name                         = "peer-${local.name}-to-hub"
  resource_group_name          = module.resource_group.name
  virtual_network_name         = "vnet-${local.name}"
  remote_virtual_network_id    = data.azurerm_virtual_network.hub.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
  use_remote_gateways          = var.use_hub_gateway

  depends_on = [module.spoke_vnet, azurerm_virtual_network_peering.hub_to_spoke]
}

# ── Egress: NAT gateway (enable_firewall = false) ────────────────────────────

resource "azurerm_public_ip" "nat" {
  count               = var.enable_firewall ? 0 : 1
  name                = "pip-nat-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags

  lifecycle {
    # Azure fills these in, and the provider would replace the address.
    ignore_changes = [ip_tags]
  }
}

resource "azurerm_nat_gateway" "aks" {
  count               = var.enable_firewall ? 0 : 1
  name                = "nat-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  sku_name            = "Standard"
  tags                = var.tags
}

resource "azurerm_nat_gateway_public_ip_association" "aks" {
  count                = var.enable_firewall ? 0 : 1
  nat_gateway_id       = azurerm_nat_gateway.aks[0].id
  public_ip_address_id = azurerm_public_ip.nat[0].id
}

# ── Egress: Azure Firewall (enable_firewall = true) ──────────────────────────

# The default route is a separate resource: it needs the firewall, which needs a
# subnet of the VNet that already references this table.
resource "azurerm_route_table" "egress" {
  count               = var.enable_firewall ? 1 : 0
  name                = "rt-egress-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

resource "azurerm_public_ip" "firewall" {
  count               = var.enable_firewall ? 1 : 0
  name                = "pip-afw-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = var.tags

  lifecycle {
    ignore_changes = [ip_tags]
  }
}

resource "azurerm_firewall_policy" "aks" {
  count                    = var.enable_firewall ? 1 : 0
  name                     = "afwp-${local.name}"
  resource_group_name      = module.resource_group.name
  location                 = var.location
  sku                      = "Standard"
  threat_intelligence_mode = "Alert"
  tags                     = var.tags
}

resource "azurerm_firewall" "aks" {
  count               = var.enable_firewall ? 1 : 0
  name                = "afw-${local.name}"
  location            = var.location
  resource_group_name = module.resource_group.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"
  firewall_policy_id  = azurerm_firewall_policy.aks[0].id
  tags                = var.tags

  ip_configuration {
    name                 = "ipconfig"
    subnet_id            = module.spoke_vnet.subnet_ids[local.fw_subnet_key]
    public_ip_address_id = azurerm_public_ip.firewall[0].id
  }
}

# Only what AKS itself needs. Add your workloads' destinations here.
resource "azurerm_firewall_policy_rule_collection_group" "aks" {
  count              = var.enable_firewall ? 1 : 0
  name               = "aks-egress"
  firewall_policy_id = azurerm_firewall_policy.aks[0].id
  priority           = 200

  application_rule_collection {
    name     = "aks-fqdn"
    priority = 200
    action   = "Allow"
    rule {
      name = "aks-service"
      protocols {
        type = "Https"
        port = 443
      }
      protocols {
        type = "Http"
        port = 80
      }
      source_addresses      = [var.node_subnet_prefix]
      destination_fqdn_tags = ["AzureKubernetesService"]
    }
  }

  network_rule_collection {
    name     = "aks-net"
    priority = 100
    action   = "Allow"
    rule {
      name                  = "ntp"
      protocols             = ["UDP"]
      source_addresses      = [var.node_subnet_prefix]
      destination_addresses = ["*"]
      destination_ports     = ["123"]
    }
    rule {
      name                  = "azure-cloud"
      protocols             = ["TCP", "UDP"]
      source_addresses      = [var.node_subnet_prefix]
      destination_addresses = ["AzureCloud.${var.location}"]
      destination_ports     = ["1194", "9000", "443"]
    }
  }
}

resource "azurerm_route" "default_to_firewall" {
  count                  = var.enable_firewall ? 1 : 0
  name                   = "default-to-firewall"
  resource_group_name    = module.resource_group.name
  route_table_name       = azurerm_route_table.egress[0].name
  address_prefix         = "0.0.0.0/0"
  next_hop_type          = "VirtualAppliance"
  next_hop_in_ip_address = azurerm_firewall.aks[0].ip_configuration[0].private_ip_address
}

# ── Private DNS for the API server, linked to hub and spoke ──────────────────

resource "azurerm_private_dns_zone" "aks" {
  name                = "privatelink.${var.location}.azmk8s.io"
  resource_group_name = module.resource_group.name
  tags                = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "aks_hub" {
  name                  = "link-aks-hub"
  resource_group_name   = module.resource_group.name
  private_dns_zone_name = azurerm_private_dns_zone.aks.name
  virtual_network_id    = data.azurerm_virtual_network.hub.id
  registration_enabled  = false
  tags                  = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "aks_spoke" {
  name                  = "link-aks-spoke"
  resource_group_name   = module.resource_group.name
  private_dns_zone_name = azurerm_private_dns_zone.aks.name
  virtual_network_id    = module.spoke_vnet.vnet_id
  registration_enabled  = false
  tags                  = var.tags
}
