variable "name" {
  description = "Disk Encryption Set name"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group name"
  type        = string
}

variable "key_vault_key_id" {
  description = "Key Vault key ID used as the KEK. Use the versionless ID together with auto_key_rotation_enabled = true so the set auto-tracks rotation."
  type        = string
}

variable "auto_key_rotation_enabled" {
  description = "Automatically rotate to the latest key version. Required when key_vault_key_id is versionless."
  type        = bool
  default     = true
}

variable "encryption_type" {
  description = "Encryption type for the set."
  type        = string
  default     = "EncryptionAtRestWithCustomerKey"
}

variable "identity_type" {
  description = "Managed identity type for the set: SystemAssigned or UserAssigned."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs (only used when identity_type = UserAssigned)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
