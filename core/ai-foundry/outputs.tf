output "id" {
  description = "Foundry account resource ID."
  value       = azurerm_cognitive_account.this.id
}

output "endpoint" {
  description = "Foundry account endpoint; requires private DNS and private endpoint connectivity."
  value       = azurerm_cognitive_account.this.endpoint
}

output "principal_id" {
  description = "Foundry account system-assigned managed identity object ID."
  value       = azurerm_cognitive_account.this.identity[0].principal_id
}

output "project_id" {
  description = "Foundry project resource ID."
  value       = azurerm_cognitive_account_project.this.id
}

output "project_endpoints" {
  description = "Foundry project endpoint URLs."
  value       = azurerm_cognitive_account_project.this.endpoints
}

output "project_principal_id" {
  description = "Foundry project system-assigned managed identity object ID."
  value       = azurerm_cognitive_account_project.this.identity[0].principal_id
}

output "deployment_ids" {
  description = "Model deployment resource IDs keyed by deployment name."
  value       = { for name, deployment in azurerm_cognitive_deployment.this : name => deployment.id }
}
