variable "name" {
  description = "Container registry name (5-50 alphanumeric, globally unique)"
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

variable "cmk_identity_id" {
  description = "User-assigned identity resource ID used to wrap/unwrap the CMK."
  type        = string
}

variable "cmk_identity_client_id" {
  description = "Client ID of the user-assigned identity used for the CMK."
  type        = string
}

variable "cmk_key_id" {
  description = "Versionless Key Vault key ID for the registry CMK. Empty string disables CMK."
  type        = string
  default     = ""
}

variable "zone_redundancy_enabled" {
  description = "Enable zone redundancy (Premium only)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}
