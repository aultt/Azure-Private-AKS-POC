# Deployment guide and lessons learned

## Prerequisites

1. OpenTofu 1.9+ or Terraform 1.9+, the Azure CLI signed in, and `kubectl` with
   `kubelogin`.
2. A hub in the same tenant, in any region or subscription, with:
   - a VNet that does not overlap `spoke_address_space`;
   - a subnet for private endpoints (`hub_privatelink_subnet_name`);
   - a `privatelink.vaultcore.azure.net` private DNS zone in the same resource
     group as the VNet, linked to that VNet.
3. A machine that reaches the hub's private endpoints **and** resolves
   `privatelink.vaultcore.azure.net` to them: a VM or runner in the hub, or an
   on-premises machine over VPN/ExpressRoute that forwards the zone to a DNS
   resolver in the hub. Without this, creating the keys fails.
4. These resource providers registered: `Microsoft.Compute`,
   `Microsoft.ContainerRegistry`, `Microsoft.ContainerService`,
   `Microsoft.Insights`, `Microsoft.KeyVault`, `Microsoft.ManagedIdentity`,
   `Microsoft.Network`, `Microsoft.OperationalInsights`,
   `Microsoft.OperationsManagement`.
5. Permissions: create resources **and** role assignments in the cluster
   subscription, for example Owner. In the hub: create private endpoints, peerings
   and DNS zone links in its resource group, for example Contributor there.
6. VM size and quota for 24 vCPUs. "Not available for subscription" is a separate
   limit from quota, so check both:
   ```sh
   az vm list-skus --location centralus --size Standard_D4s_v5 -o table
   az vm list-usage --location centralus -o table
   ```
7. A region that supports API Server VNet Integration.
8. An Entra ID group for cluster admins, in `admin_group_object_ids`. Local
   accounts are disabled, so without it nobody can use the cluster until you
   assign an Azure Kubernetes Service RBAC role.

## Deploy

```sh
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
cp terraform.tfvars.example terraform.tfvars   # set the hub names
tofu init
tofu plan
tofu apply
```

The original took about 20 minutes to build.

## Verify

From a machine that resolves `privatelink.<region>.azmk8s.io` through the hub:

```sh
RG=$(tofu output -raw resource_group_name)
AKS=$(tofu output -raw cluster_name)
az aks get-credentials -g "$RG" -n "$AKS"
kubelogin convert-kubeconfig -l azurecli
kubectl get nodes

az aks show -g "$RG" -n "$AKS" --query \
  "{private:apiServerAccessProfile.enablePrivateCluster, kms:securityProfile.azureKeyVaultKms.enabled, diskEncryptionSet:diskEncryptionSetId}"
```

To reach the API server from on premises, set `use_hub_gateway = true` (the hub
must already have a gateway) and route the spoke's address space over the VPN.

## Lessons learned

1. **KMS wants a versioned key ID.** The Disk Encryption Set and ACR take a
   versionless ID and follow rotation. AKS does not: a new etcd key version needs
   another apply.
2. **AKS creates its own endpoint to the KMS vault**, so the control-plane identity
   needs Key Vault Contributor on the vault as well as key permissions.
3. **A reused private endpoint IP can stall Key Vault.** After recreating the
   endpoint on a just-released dynamic IP, the vault's data plane was unreachable
   for 20-30 minutes. Pin an unused address with `keyvault_private_ip`.
4. **Zones differ by subscription as well as region.** If AKS rejects a zone, set
   `availability_zones` to a subset.
5. **Public IPs replaced on every apply.** Azure fills in `ip_tags`, and the
   provider then wants to replace the address. `ignore_changes = [ip_tags]` stops it.
6. **`azapi` needs an explicit subscription** when the cluster and hub are in
   different ones. Otherwise the resource group lands in the wrong subscription.
7. **AMPLS brings a blob DNS zone.** With `privatelink.blob.core.windows.net` linked
   to the spoke, a storage account that has a private link but no record in that
   zone resolves to NXDOMAIN from the nodes.
8. **Container Insights needs data collection rules.** The add-on is enabled with
   managed identity authentication, but this stack creates no data collection rule
   or endpoint. Add them before relying on container logs.

## What has been tested

An earlier version was deployed end to end in July 2026, with the hub in a
different region and subscription, and destroyed in August 2026. This public copy
changed resource names and address ranges, added a random name suffix, made the
hub inputs required, lets AKS choose the Kubernetes version (the original ran
1.34), uses all three zones (the original used two), makes the cluster wait for
its egress rules, and turned off module telemetry. It has passed offline
validation and mocked tests, **not** a fresh Azure deployment. The NAT gateway
option in its current form has only been tested offline.
