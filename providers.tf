locals {
  hub_subscription_id = var.hub_subscription_id != null ? var.hub_subscription_id : var.subscription_id
}

# Cluster and spoke. A null subscription falls back to ARM_SUBSCRIPTION_ID.
provider "azurerm" {
  subscription_id = var.subscription_id

  features {
    key_vault {
      # The vault has purge protection (required for customer-managed keys), so it
      # cannot be purged during the soft-delete window.
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
  }

  # Register the resource providers listed in DEPLOYMENT.md yourself.
  resource_provider_registrations = "none"
}

# Hub: VNet lookups, the Key Vault private endpoint and the hub side of the
# peering. Same tenant, optionally another subscription.
provider "azurerm" {
  alias           = "hub"
  subscription_id = local.hub_subscription_id

  features {}
  resource_provider_registrations = "none"
}

# Backs the Azure Verified Modules. It must target the cluster subscription, or
# the resource group is created in the wrong one.
provider "azapi" {
  subscription_id = var.subscription_id
}
