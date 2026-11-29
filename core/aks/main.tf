module "identity" {
  source = "../managed-identity"

  name                = "${var.name}-identity"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

module "kubelet_identity" {
  source = "../managed-identity"

  name                = "${var.name}-kubelet"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags
}

module "network_roles" {
  source = "../role-assignment"

  assignments = {
    subnet = {
      scope                            = var.subnet_id
      principal_id                     = module.identity.principal_id
      role_definition_name             = "Network Contributor"
      skip_service_principal_aad_check = true
    }
    kubelet = {
      scope                            = module.kubelet_identity.id
      principal_id                     = module.identity.principal_id
      role_definition_name             = "Managed Identity Operator"
      skip_service_principal_aad_check = true
    }
  }
}

resource "azurerm_kubernetes_cluster" "this" {
  name                              = var.name
  resource_group_name               = var.resource_group_name
  location                          = var.location
  dns_prefix                        = var.name
  kubernetes_version                = var.kubernetes_version
  sku_tier                          = var.sku_tier
  private_cluster_enabled           = var.private_cluster_enabled
  private_dns_zone_id               = var.private_cluster_enabled ? "System" : null
  local_account_disabled            = true
  role_based_access_control_enabled = true
  oidc_issuer_enabled               = true
  workload_identity_enabled         = true
  tags                              = var.tags

  default_node_pool {
    name            = "system"
    vm_size         = var.system_node_pool.vm_size
    node_count      = var.system_node_pool.node_count
    vnet_subnet_id  = var.subnet_id
    max_pods        = var.system_node_pool.max_pods
    os_disk_size_gb = var.system_node_pool.os_disk_size_gb
    zones           = var.system_node_pool.zones
    tags            = var.tags
  }

  identity {
    type         = "UserAssigned"
    identity_ids = [module.identity.id]
  }

  kubelet_identity {
    client_id                 = module.kubelet_identity.client_id
    object_id                 = module.kubelet_identity.principal_id
    user_assigned_identity_id = module.kubelet_identity.id
  }

  azure_active_directory_role_based_access_control {
    tenant_id          = var.tenant_id
    azure_rbac_enabled = true
  }

  dynamic "api_server_access_profile" {
    for_each = var.private_cluster_enabled ? [] : [var.api_server_authorized_ip_ranges]

    content {
      authorized_ip_ranges = api_server_access_profile.value
    }
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "azure"
    pod_cidr            = var.pod_cidr
    service_cidr        = var.service_cidr
    dns_service_ip      = var.dns_service_ip
    outbound_type       = "loadBalancer"
    load_balancer_sku   = "standard"
  }

  depends_on = [module.network_roles]

  lifecycle {
    precondition {
      condition     = var.private_cluster_enabled || length(var.api_server_authorized_ip_ranges) > 0
      error_message = "Public API access requires at least one authorized IP range."
    }
  }
}

resource "azurerm_kubernetes_cluster_node_pool" "this" {
  for_each = var.user_node_pools

  name                  = each.key
  kubernetes_cluster_id = azurerm_kubernetes_cluster.this.id
  vm_size               = each.value.vm_size
  node_count            = each.value.node_count
  vnet_subnet_id        = var.subnet_id
  mode                  = "User"
  os_type               = "Linux"
  max_pods              = each.value.max_pods
  os_disk_size_gb       = each.value.os_disk_size_gb
  zones                 = each.value.zones
  node_labels           = each.value.node_labels
  node_taints           = each.value.node_taints
  tags                  = var.tags
}

module "acr_roles" {
  source = "../role-assignment"

  assignments = {
    for name, registry in var.container_registries : name => {
      scope                            = registry.id
      principal_id                     = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
      role_definition_name             = registry.role_definition_name
      skip_service_principal_aad_check = true
    }
  }
}

module "admin_roles" {
  source = "../role-assignment"

  assignments = {
    for name, principal_id in var.admin_principal_ids : name => {
      scope                = azurerm_kubernetes_cluster.this.id
      principal_id         = principal_id
      role_definition_name = "Azure Kubernetes Service RBAC Cluster Admin"
    }
  }
}
