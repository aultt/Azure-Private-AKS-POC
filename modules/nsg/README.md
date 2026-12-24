# nsg

Network security group, wrapping the Azure Verified Module
`Azure/avm-res-network-networksecuritygroup/azurerm`, pinned exactly because the
dependency lock file covers providers, not modules. Module telemetry is off.
Without `security_rules` it has only Azure's default rules.

Outputs: `id`, `name`.
