variable "name" {
  description = "AKS cluster name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group for the managed cluster object"
  type        = string
}

variable "node_resource_group" {
  description = "Name of the auto-created RG that holds node/infra resources (MC_*)"
  type        = string
}

variable "dns_prefix" {
  description = "DNS prefix for the private cluster"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version (control plane + initial node pools). Null uses the AKS default for the region."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "Cluster SKU tier: Free, Standard (Uptime SLA), or Premium"
  type        = string
  default     = "Standard"
}

variable "private_dns_zone_id" {
  description = "BYO private DNS zone resource ID (privatelink.<region>.azmk8s.io). The cluster identity must hold Private DNS Zone Contributor on it before create. Use \"System\" to let AKS manage a zone, or \"None\" to bring your own DNS."
  type        = string
}

variable "cluster_identity_id" {
  description = "User-assigned identity resource ID for the control plane"
  type        = string
}

variable "node_subnet_id" {
  description = "Subnet ID for node pools. The cluster identity must hold Network Contributor on it before create."
  type        = string
}

variable "api_server_subnet_id" {
  description = "Subnet ID (delegated to Microsoft.ContainerService/managedClusters) for API Server VNet Integration."
  type        = string
}

variable "disk_encryption_set_id" {
  description = "Disk Encryption Set ID for node OS/data disk CMK"
  type        = string
}

variable "kms_key_id" {
  description = "Versioned Key Vault key ID used by KMS to encrypt etcd (Kubernetes Secrets)"
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID for Container Insights + Defender"
  type        = string
}

variable "admin_group_object_ids" {
  description = "Entra ID group object IDs granted cluster-admin via Azure RBAC"
  type        = list(string)
  default     = []
}

variable "outbound_type" {
  description = "Egress path: loadBalancer, userAssignedNATGateway, or userDefinedRouting. NAT/UDR keep the cluster off a public ingress path."
  type        = string
  default     = "userAssignedNATGateway"
}

variable "service_cidr" {
  description = "Kubernetes service CIDR (must not overlap the VNet or pod CIDR)"
  type        = string
  default     = "10.245.0.0/16"
}

variable "dns_service_ip" {
  description = "Cluster DNS service IP (within service_cidr)"
  type        = string
  default     = "10.245.0.10"
}

variable "pod_cidr" {
  description = "Overlay pod CIDR (not routable in the VNet)"
  type        = string
  default     = "10.244.0.0/16"
}

variable "max_pods" {
  description = "Max pods per node"
  type        = number
  default     = 110
}

variable "automatic_upgrade_channel" {
  description = "Control-plane auto-upgrade channel: patch, rapid, stable, node-image, or none"
  type        = string
  default     = "patch"
}

variable "node_os_upgrade_channel" {
  description = "Node OS auto-upgrade channel: NodeImage, SecurityPatch, None, Unmanaged"
  type        = string
  default     = "NodeImage"
}

variable "system_node_pool" {
  description = "System (critical add-ons) node pool config"
  type = object({
    name      = optional(string, "system")
    vm_size   = optional(string, "Standard_D4s_v5")
    os_sku    = optional(string, "AzureLinux")
    min_count = optional(number, 3)
    max_count = optional(number, 5)
    zones     = optional(list(string), ["1", "2", "3"])
  })
  default = {}
}

variable "enable_user_pool" {
  description = "Provision a separate user (workload) node pool"
  type        = bool
  default     = true
}

variable "user_node_pool" {
  description = "User (workload) node pool config"
  type = object({
    name      = optional(string, "user")
    vm_size   = optional(string, "Standard_D4s_v5")
    os_sku    = optional(string, "AzureLinux")
    min_count = optional(number, 3)
    max_count = optional(number, 6)
    zones     = optional(list(string), ["1", "2", "3"])
  })
  default = {}
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
