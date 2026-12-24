# Private AKS PoC

Terraform/OpenTofu example of an AKS cluster with no public API server, registry
or Key Vault endpoint, and customer-managed keys for node disks, etcd and the
container registry. It deploys as a spoke of a hub VNet you already have.

This is a proof of concept, not a production baseline or compliance
certification. All names, IDs and addresses here are examples.

## Architecture

![Private AKS architecture](architecture.png)

The image is rendered from [architecture.mmd](architecture.mmd):

```sh
npx --yes --package @mermaid-js/mermaid-cli mmdc -i architecture.mmd -o architecture.png -b white -s 2
```

## How it works, and where it stops

1. Admins and OpenTofu connect from the hub network, or through its VPN. The API server,
   registry and Key Vault have no public endpoint.
2. OpenTofu creates three keys in the Key Vault through a private endpoint in the hub.
   They encrypt the node disks, the Kubernetes Secrets in etcd, and the registry.
3. Nodes pull images from the registry over a private endpoint, using a managed identity.
4. All other outbound traffic goes through Azure Firewall, or a NAT gateway.

| Do not assume | Because |
|---------------|---------|
| The firewall stops data leaving | It allows port 443 to `AzureCloud.<region>`, which includes other customers' Azure resources. The NAT gateway option filters nothing |
| Every service is private | Log Analytics ingestion is private, but queries work from the internet with an Entra ID sign-in |
| Your keys encrypt everything | They cover disks, etcd and the registry. Log Analytics uses Microsoft-managed keys |
| The three keys are isolated from each other | They share a vault that uses access policies, and the cluster identity is Key Vault Contributor there, which lets it change those policies |
| Losing a key is recoverable | If the etcd key or its vault is permanently deleted, the cluster's Secrets are lost |

⚠️ **Kubernetes 1.37 and later.** This stack encrypts etcd with the method Microsoft now
calls [legacy](https://learn.microsoft.com/azure/aks/use-kms-etcd-encryption). New clusters
on 1.37 or later always use its
[replacement](https://learn.microsoft.com/azure/aks/kms-data-encryption), which this stack
does not support. `kubernetes_version` is unset by default, so AKS picks the version: check
what your region defaults to, and set an earlier supported version if needed.

## What has been tested

| Check | Result |
|-------|--------|
| Cluster with private API server, both node pools and etcd encryption | Built live, July 2026, earlier version on Kubernetes 1.34 |
| Hub in another region and subscription | Worked live, same deployment |
| Egress through Azure Firewall | Ran live, same deployment |
| NAT gateway option in its current form | Offline only |
| Tear down | Completed live, August 2026 |
| Workloads, key rotation, upgrades, recovery | No recorded test |
| This public copy | Offline validation and mocked tests only |

Details: [what has been tested](DEPLOYMENT.md#what-has-been-tested).

## Before you start

- OpenTofu or Terraform 1.9+, the Azure CLI, `kubectl` and `kubelogin`.
- An existing hub VNet with a private endpoint subnet and a
  `privatelink.vaultcore.azure.net` DNS zone.
- A machine that reaches **and resolves** the hub's private endpoints. Without it,
  creating the keys fails.
- Quota for 24 vCPUs in a region with API Server VNet Integration.
- Permission to create role assignments, and an Entra ID group for cluster admins.

Full list: [prerequisites](DEPLOYMENT.md#prerequisites).

## Layout

| Path | Purpose |
|------|---------|
| `main.tf` | Names, resource group, identities, role assignments, cluster |
| `network.tf` | Spoke VNet, hub peering, firewall or NAT egress, API server DNS |
| `keyvault.tf` | Private Key Vault, its hub endpoint, three keys, Disk Encryption Set |
| `registry.tf` | Private container registry |
| `monitoring.tf` | Log Analytics and Azure Monitor Private Link Scope (AMPLS) |
| [modules/private-aks](modules/private-aks/README.md) | The cluster and its node pools |
| [modules/private-acr](modules/private-acr/README.md) | Premium registry with a customer-managed key |
| [modules/disk-encryption-set](modules/disk-encryption-set/README.md) | Disk Encryption Set |
| [modules/private-endpoint](modules/private-endpoint/README.md) | Private endpoint with DNS zone group |
| [modules/vnet](modules/vnet/README.md), [nsg](modules/nsg/README.md), [resource-group](modules/resource-group/README.md) | Wrappers around Azure Verified Modules |
| [examples](examples/README.md) | Variable files for common setups |
| [tests](tests/poc.tftest.hcl) | Offline tests with mocked providers |
| [DEPLOYMENT.md](DEPLOYMENT.md) | Prerequisites, deploy, verify, lessons learned |

## Validate offline

No Azure credentials needed:

```sh
tofu init -backend=false
tofu fmt -check -recursive
tofu validate
tofu test
```

The cluster module has its own tests: run `tofu init -backend=false` and
`tofu test` in `modules/private-aks`.

## Deploy

⚠️ This creates billable resources. By default: six `Standard_D4s_v5` nodes (24
vCPUs), Azure Firewall Standard (roughly 900 USD a month on its own, before
traffic), a Premium registry, private endpoints and Log Analytics.

You need an existing hub, and the machine running OpenTofu must reach the hub's
private endpoints. Read [DEPLOYMENT.md](DEPLOYMENT.md) first.

```sh
az login
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
cp terraform.tfvars.example terraform.tfvars   # set the hub names
tofu init
tofu plan
tofu apply
```

`terraform` works in place of `tofu`. State is local by default and contains
sensitive values: configure a protected backend for anything shared, and never
commit it.

Tear down with `tofu destroy`. The Key Vault has purge protection, so the deleted
vault stays recoverable, and its name reserved, for 7 days.

## Design choices

- **API Server VNet Integration.** AKS requires it when etcd encryption (KMS) uses
  a private Key Vault.
- **The Key Vault endpoint is in the hub.** Keys are created over the vault's data
  plane, so the endpoint has to be somewhere the deploying machine can reach
  before the spoke is useful.
- **The hub owns the Key Vault DNS zone.** This stack only links the spoke to it,
  so destroying the cluster cannot break DNS for other endpoints.
- **Access policies on the vault.** Key access then does not depend on role
  assignments. Creating the cluster still does.
- **Entra ID only.** Local accounts are disabled and Azure RBAC authorizes
  Kubernetes access.
- **Firewall or NAT gateway.** `enable_firewall = true` allows only what AKS needs.
  `false` is much cheaper but does not filter egress.
- **Random name suffix.** Key Vault and registry names are global, and a
  soft-deleted vault keeps its name.

## Lessons learned

The ones most likely to cost you time. All of them are in
[DEPLOYMENT.md](DEPLOYMENT.md#lessons-learned).

- **etcd needs a versioned key ID.** Disks and the registry follow key rotation on their
  own. etcd needs another apply for each new key version.
- **AKS makes its own endpoint to the Key Vault.** The cluster identity needs Key Vault
  Contributor as well as key permissions, or creation fails.
- **A reused private IP can stall Key Vault** for 20-30 minutes. Pin an unused address
  with `keyvault_private_ip`.
- **Zones differ by subscription**, not only by region.

## Not covered

Creating the hub, ingress, workloads and their firewall rules, NSG rules (the NSGs
have only Azure's defaults), private Log Analytics queries, and the data
collection rules Container Insights needs (see DEPLOYMENT.md).

## License

[MIT](LICENSE)
