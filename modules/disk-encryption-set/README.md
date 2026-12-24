# disk-encryption-set

Disk Encryption Set for a customer-managed key. Use a versionless
`key_vault_key_id` with `auto_key_rotation_enabled = true` (the default). The
vault needs purge protection, and the set's identity needs `Get`, `WrapKey` and
`UnwrapKey` on the key.

Outputs: `id`, `identity_principal_id` (system-assigned identity only).
