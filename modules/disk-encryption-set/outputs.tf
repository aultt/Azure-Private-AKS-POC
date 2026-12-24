output "id" {
  description = "Disk Encryption Set resource ID"
  value       = azurerm_disk_encryption_set.this.id
}

output "identity_principal_id" {
  description = "Principal ID of the set's managed identity (system-assigned only)"
  value       = try(azurerm_disk_encryption_set.this.identity[0].principal_id, null)
}
