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

## Not covered

Creating the hub, ingress, workloads and their firewall rules, NSG rules (the NSGs
have only Azure's defaults), private Log Analytics queries, and the data
collection rules Container Insights needs (see DEPLOYMENT.md).

## License

[MIT](LICENSE)
