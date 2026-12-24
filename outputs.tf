output "resource_group_name" {
  description = "Resource group holding the cluster and spoke"
  value       = module.resource_group.name
}

output "cluster_name" {
  description = "AKS cluster name"
  value       = module.aks.name
}

output "cluster_private_fqdn" {
  description = "Private API server FQDN"
  value       = module.aks.private_fqdn
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL for workload identity federation"
  value       = module.aks.oidc_issuer_url
}

output "node_resource_group" {
  description = "Resource group AKS creates for the nodes"
  value       = module.aks.node_resource_group
}

output "acr_login_server" {
  description = "Private container registry login server"
  value       = module.acr.login_server
}

output "key_vault_uri" {
  description = "URI of the Key Vault holding the customer-managed keys"
  value       = azurerm_key_vault.aks.vault_uri
}

output "spoke_vnet_id" {
  description = "Spoke VNet resource ID"
  value       = module.spoke_vnet.vnet_id
}

output "outbound_type" {
  description = "Cluster egress path"
  value       = var.enable_firewall ? "userDefinedRouting" : "userAssignedNATGateway"
}
