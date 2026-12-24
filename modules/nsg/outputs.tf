output "id" {
  description = "NSG resource ID"
  value       = module.nsg.resource_id
}

output "name" {
  description = "NSG name"
  value       = var.name
}
