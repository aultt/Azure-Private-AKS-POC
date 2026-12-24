output "id" {
  description = "Resource group resource ID"
  value       = module.resource_group.resource_id
}

output "name" {
  description = "Resource group name"
  # Source from the created resource (not var.name) so consumers of this output
  # get a real dependency edge on the RG — a static value lets Terraform create
  # RG-scoped resources in parallel with the RG, causing ResourceGroupNotFound.
  value = module.resource_group.name
}
