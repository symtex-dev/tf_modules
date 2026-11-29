mock_provider "azurerm" {
  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/aks-rg/providers/Microsoft.ManagedIdentity/userAssignedIdentities/aks-identity"
      principal_id = "11111111-1111-1111-1111-111111111111"
      client_id    = "33333333-3333-3333-3333-333333333333"
    }
  }

  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/aks-rg/providers/Microsoft.ContainerService/managedClusters/test-aks"
    }
  }
}

override_module {
  target = module.kubelet_identity
  outputs = {
    id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/aks-rg/providers/Microsoft.ManagedIdentity/userAssignedIdentities/kubelet"
    client_id    = "33333333-3333-3333-3333-333333333333"
    principal_id = "22222222-2222-2222-2222-222222222222"
    tenant_id    = "44444444-4444-4444-4444-444444444444"
  }
}

variables {
  name                = "test-aks"
  resource_group_name = "aks-rg"
  location            = "westeurope"
  subnet_id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/network-rg/providers/Microsoft.Network/virtualNetworks/spoke/subnets/aks"
  tenant_id           = "44444444-4444-4444-4444-444444444444"
  system_node_pool    = { vm_size = "Standard_D4s_v5" }
  pod_cidr            = "10.244.0.0/16"
  service_cidr        = "10.240.0.0/16"
  dns_service_ip      = "10.240.0.10"
}

run "private_defaults" {
  command = apply

  assert {
    condition = (
      azurerm_kubernetes_cluster.this.private_cluster_enabled &&
      azurerm_kubernetes_cluster.this.private_dns_zone_id == "System" &&
      azurerm_kubernetes_cluster.this.local_account_disabled &&
      azurerm_kubernetes_cluster.this.azure_active_directory_role_based_access_control[0].azure_rbac_enabled &&
      azurerm_kubernetes_cluster.this.workload_identity_enabled &&
      azurerm_kubernetes_cluster.this.oidc_issuer_enabled &&
      azurerm_kubernetes_cluster.this.default_node_pool[0].vnet_subnet_id == var.subnet_id &&
      azurerm_kubernetes_cluster.this.default_node_pool[0].node_count == 3
    )
    error_message = "Private defaults must use Entra RBAC, workload identity and the caller's node subnet."
  }

  assert {
    condition = (
      azurerm_kubernetes_cluster.this.network_profile[0].network_plugin_mode == "overlay" &&
      azurerm_kubernetes_cluster.this.network_profile[0].pod_cidr == var.pod_cidr &&
      azurerm_kubernetes_cluster.this.network_profile[0].service_cidr == var.service_cidr &&
      length(azurerm_kubernetes_cluster_node_pool.this) == 0
    )
    error_message = "Overlay ranges must be preserved and optional workload pools absent."
  }
}

run "public_api_and_workloads" {
  command = apply

  variables {
    private_cluster_enabled         = false
    api_server_authorized_ip_ranges = ["203.0.113.42/32"]
    user_node_pools = {
      apps = {
        vm_size     = "Standard_D4s_v5"
        node_count  = 2
        node_labels = { workload = "apps" }
      }
    }
    container_registries = {
      images = {
        id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/images/providers/Microsoft.ContainerRegistry/registries/images"
      }
    }
    admin_principal_ids = { admins = "55555555-5555-5555-5555-555555555555" }
  }

  assert {
    condition = (
      !azurerm_kubernetes_cluster.this.private_cluster_enabled &&
      one(azurerm_kubernetes_cluster.this.api_server_access_profile[0].authorized_ip_ranges) == "203.0.113.42/32" &&
      azurerm_kubernetes_cluster_node_pool.this["apps"].node_count == 2 &&
      azurerm_kubernetes_cluster_node_pool.this["apps"].mode == "User" &&
      azurerm_kubernetes_cluster_node_pool.this["apps"].vnet_subnet_id == var.subnet_id &&
      azurerm_kubernetes_cluster_node_pool.this["apps"].node_labels["workload"] == "apps" &&
      output.kubelet_identity_object_id == "22222222-2222-2222-2222-222222222222" &&
      length(module.acr_roles.ids) == 1 &&
      length(module.admin_roles.ids) == 1
    )
    error_message = "Public access must be restricted, workload pools attached, and registry/admin assignments created."
  }
}

run "reject_unrestricted_public_api" {
  command = plan

  variables {
    private_cluster_enabled = false
  }

  expect_failures = [azurerm_kubernetes_cluster.this]
}

run "reject_open_ip_range" {
  command = plan

  variables {
    private_cluster_enabled         = false
    api_server_authorized_ip_ranges = ["0.0.0.0/0"]
  }

  expect_failures = [var.api_server_authorized_ip_ranges]
}

run "reject_reserved_pool_name" {
  command = plan

  variables {
    user_node_pools = { system = { vm_size = "Standard_D4s_v5" } }
  }

  expect_failures = [var.user_node_pools]
}
