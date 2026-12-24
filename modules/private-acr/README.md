# private-acr

Premium container registry with public access and the admin user disabled,
encrypted with a customer-managed key. The caller adds the private endpoint.

The identity in `cmk_identity_id` must already hold `Get`, `WrapKey` and
`UnwrapKey` on the key: ACR reads it during creation. Use a versionless
`cmk_key_id` so the registry follows key rotation. An empty string turns the
customer-managed key off.

Outputs: `id`, `name`, `login_server`.
