mock_provider "azurerm" {
  mock_resource "azurerm_cognitive_account" {
    defaults = {
      id       = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/ai-rg/providers/Microsoft.CognitiveServices/accounts/example"
      endpoint = "https://example.cognitiveservices.azure.com/"
    }
  }

  mock_resource "azurerm_cognitive_account_project" {
    defaults = {
      id        = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/ai-rg/providers/Microsoft.CognitiveServices/accounts/example/projects/example"
      endpoints = { "AI Foundry API" = "https://example.services.ai.azure.com/api/projects/example" }
    }
  }
}

variables {
  name                  = "example"
  resource_group_name   = "ai-rg"
  location              = "eastus"
  custom_subdomain_name = "example-unique"
  project = {
    name         = "example"
    display_name = "Example project"
  }
  model_deployments = {
    chat = {
      model_format  = "OpenAI"
      model_name    = "gpt-4o"
      model_version = "2024-11-20"
      sku_name      = "GlobalStandard"
      capacity      = 1
    }
    embedding = {
      model_format           = "OpenAI"
      model_name             = "text-embedding-3-small"
      model_version          = "1"
      sku_name               = "Standard"
      capacity               = 2
      version_upgrade_option = "NoAutoUpgrade"
    }
  }
  tags = { environment = "test" }
}

run "foundry_project_and_deployments" {
  command = apply

  assert {
    condition = (
      azurerm_cognitive_account.this.kind == "AIServices" &&
      azurerm_cognitive_account.this.sku_name == "S0" &&
      azurerm_cognitive_account.this.custom_subdomain_name == "example-unique" &&
      azurerm_cognitive_account.this.project_management_enabled &&
      !azurerm_cognitive_account.this.public_network_access_enabled &&
      azurerm_cognitive_account.this.local_auth_enabled &&
      azurerm_cognitive_account.this.identity[0].type == "SystemAssigned" &&
      azurerm_cognitive_account.this.tags["environment"] == "test"
    )
    error_message = "The account must be private, allow API keys, and enable Foundry project management with a managed identity."
  }

  assert {
    condition = (
      azurerm_cognitive_account_project.this.cognitive_account_id == azurerm_cognitive_account.this.id &&
      azurerm_cognitive_account_project.this.identity[0].type == "SystemAssigned" &&
      azurerm_cognitive_account_project.this.display_name == "Example project" &&
      output.project_id == azurerm_cognitive_account_project.this.id &&
      output.endpoint == "https://example.cognitiveservices.azure.com/"
    )
    error_message = "The project must belong to the Foundry account and expose its ID and account endpoint."
  }

  assert {
    condition = (
      length(azurerm_cognitive_deployment.this) == 2 &&
      azurerm_cognitive_deployment.this["chat"].cognitive_account_id == azurerm_cognitive_account.this.id &&
      azurerm_cognitive_deployment.this["chat"].model[0].name == "gpt-4o" &&
      azurerm_cognitive_deployment.this["chat"].model[0].version == "2024-11-20" &&
      azurerm_cognitive_deployment.this["chat"].sku[0].name == "GlobalStandard" &&
      azurerm_cognitive_deployment.this["chat"].sku[0].capacity == 1 &&
      azurerm_cognitive_deployment.this["embedding"].version_upgrade_option == "NoAutoUpgrade" &&
      length(output.deployment_ids) == 2
    )
    error_message = "Each supplied deployment must use the requested model and SKU and expose its ID."
  }
}

run "reject_empty_deployments" {
  command = plan

  variables {
    model_deployments = {}
  }

  expect_failures = [var.model_deployments]
}

run "reject_invalid_capacity" {
  command = plan

  variables {
    model_deployments = {
      bad = {
        model_format  = "OpenAI"
        model_name    = "gpt-4o"
        model_version = "2024-11-20"
        sku_name      = "GlobalStandard"
        capacity      = 0
      }
    }
  }

  expect_failures = [var.model_deployments]
}

run "reject_invalid_subdomain" {
  command = plan

  variables {
    custom_subdomain_name = "-invalid"
  }

  expect_failures = [var.custom_subdomain_name]
}
