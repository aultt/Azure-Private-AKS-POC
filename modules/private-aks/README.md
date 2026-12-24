# private-aks

A private AKS cluster and an optional user node pool. The caller provides the
identity, subnets, DNS zone, keys and role assignments.

- Private API server through API Server VNet Integration, no public FQDN
- Node disks encrypted through a Disk Encryption Set; etcd through KMS
- Entra ID with Azure RBAC, local accounts disabled
- Azure CNI Overlay with the Cilium data plane
- Workload identity, Azure Policy, Defender for Containers, Key Vault secrets
  provider, Container Insights and image cleaner enabled

Needed before the cluster is created: Network Contributor on the VNet, Private DNS
Zone Contributor on the zone, and Key Vault Contributor plus `Get`, `Encrypt`,
`Decrypt`, `WrapKey` and `UnwrapKey` on the KMS vault, all for the control-plane
identity.

`kms_key_id` must be a **versioned** key ID. Version changes to Kubernetes are
ignored after creation, because the auto-upgrade channel manages them.

Inputs are described in [variables.tf](variables.tf), outputs in
[outputs.tf](outputs.tf). Grant `AcrPull` to `kubelet_identity_object_id`.
