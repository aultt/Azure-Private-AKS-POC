variable "subscription_id" {
  description = "Subscription for the cluster and spoke. Null falls back to ARM_SUBSCRIPTION_ID."
  type        = string
  default     = null
}

variable "hub_subscription_id" {
  description = "Subscription holding the hub VNet, in the same tenant. Null uses subscription_id."
  type        = string
  default     = null
}

variable "location" {
  description = "Azure region for the cluster and spoke. It must support API Server VNet Integration, and may differ from the hub's region."
  type        = string
  default     = "centralus"
}

variable "name_prefix" {
  description = "Prefix used in resource names."
  type        = string
  default     = "privaks"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,7}$", var.name_prefix))
    error_message = "name_prefix must be 2-8 lowercase letters or digits, starting with a letter (Key Vault names are limited to 24 characters)."
  }
}

variable "tags" {
  description = "Tags applied to all resources"
  type        = map(string)
  default = {
    environment = "poc"
    workload    = "private-aks"
  }
}

# ── Existing hub ─────────────────────────────────────────────────────────────

variable "hub_resource_group_name" {
  description = "Resource group holding the hub VNet and its privatelink.vaultcore.azure.net private DNS zone"
  type        = string
}

variable "hub_vnet_name" {
  description = "Existing hub VNet to peer with"
  type        = string
}

variable "hub_privatelink_subnet_name" {
  description = "Existing hub subnet for the Key Vault private endpoint. The machine running OpenTofu must be able to reach it."
  type        = string
  default     = "snet-privatelink"
}

variable "keyvault_private_ip" {
  description = "Optional static IP for the Key Vault private endpoint, free in the hub subnet. Null = dynamic."
  type        = string
  default     = null
}

variable "use_hub_gateway" {
  description = "Let the spoke use the hub's VPN/ExpressRoute gateway. Requires a gateway in the hub."
  type        = bool
  default     = false
}

# ── Spoke networking ─────────────────────────────────────────────────────────

variable "spoke_address_space" {
  description = "Spoke VNet address space. Must not overlap the hub or on-premises networks."
  type        = list(string)
  default     = ["10.100.0.0/16"]
}

variable "node_subnet_prefix" {
  description = "Node pool subnet prefix"
  type        = string
  default     = "10.100.0.0/20"
}

variable "privatelink_subnet_prefix" {
  description = "Spoke private endpoint subnet prefix"
  type        = string
  default     = "10.100.16.0/27"
}

variable "apiserver_subnet_prefix" {
  description = "API Server VNet Integration subnet prefix (/28 or larger)"
  type        = string
  default     = "10.100.17.0/28"

  validation {
    condition     = can(cidrhost(var.apiserver_subnet_prefix, 0)) && try(tonumber(split("/", var.apiserver_subnet_prefix)[1]) <= 28, false)
    error_message = "apiserver_subnet_prefix must be a CIDR of /28 or larger."
  }
}

variable "firewall_subnet_prefix" {
  description = "AzureFirewallSubnet prefix (/26 or larger)"
  type        = string
  default     = "10.100.18.0/26"

  validation {
    condition     = can(cidrhost(var.firewall_subnet_prefix, 0)) && try(tonumber(split("/", var.firewall_subnet_prefix)[1]) <= 26, false)
    error_message = "firewall_subnet_prefix must be a CIDR of /26 or larger."
  }
}

variable "enable_firewall" {
  description = "Route egress through an Azure Firewall in the spoke. False uses a NAT gateway, which is much cheaper but does not filter egress."
  type        = bool
  default     = true
}

# ── Cluster ──────────────────────────────────────────────────────────────────

variable "kubernetes_version" {
  description = "Kubernetes version. Null uses the AKS default for the region."
  type        = string
  default     = null
}

variable "admin_group_object_ids" {
  description = "Entra ID group object IDs granted cluster-admin. Local accounts are disabled, so with an empty list nobody has access until you assign an Azure Kubernetes Service RBAC role."
  type        = list(string)
  default     = []
}

variable "availability_zones" {
  description = "Availability zones for the node pools. Use a subset if your subscription or region does not offer all three."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "enable_user_pool" {
  description = "Create a separate user (workload) node pool"
  type        = bool
  default     = true
}

variable "enable_ampls" {
  description = "Create an Azure Monitor Private Link Scope and accept Log Analytics ingestion only through it"
  type        = bool
  default     = true
}

variable "create_role_assignments" {
  description = "Create the cluster's role assignments. Cluster creation fails without them, so set false only if they are created elsewhere first."
  type        = bool
  default     = true
}
