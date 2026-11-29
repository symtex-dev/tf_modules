output "id" {
  description = "AKS resource ID."
  value       = azurerm_kubernetes_cluster.this.id
}

output "name" {
  description = "AKS cluster name."
  value       = azurerm_kubernetes_cluster.this.name
}

output "node_resource_group" {
  description = "AKS-managed resource group for nodes and networking."
  value       = azurerm_kubernetes_cluster.this.node_resource_group
}

output "private_fqdn" {
  description = "Private API server hostname, when enabled."
  value       = azurerm_kubernetes_cluster.this.private_fqdn
}

output "fqdn" {
  description = "API server hostname."
  value       = azurerm_kubernetes_cluster.this.fqdn
}

output "identity_principal_id" {
  description = "Control-plane identity object ID."
  value       = module.identity.principal_id
}

output "kubelet_identity_object_id" {
  description = "Kubelet identity used for image pulls."
  value       = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
}

output "oidc_issuer_url" {
  description = "Issuer for separately configured workload identity federation."
  value       = azurerm_kubernetes_cluster.this.oidc_issuer_url
}

output "user_node_pool_ids" {
  description = "Workload pool IDs by caller-chosen names."
  value       = { for name, pool in azurerm_kubernetes_cluster_node_pool.this : name => pool.id }
}
