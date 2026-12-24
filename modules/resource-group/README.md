# resource-group

Resource group, wrapping the Azure Verified Module
`Azure/avm-res-resources-resourcegroup/azurerm`. Module telemetry is off.

The version is pinned exactly. 0.4.1 changed the group's address in state without
a migration, which can plan a delete and recreate of the group. Review the plan
carefully when you change it.

Outputs: `id`, `name`.
