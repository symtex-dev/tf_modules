# Microsoft Foundry

Creates an `AIServices` Foundry account, one project, and one or more
caller-selected model deployments in an existing resource group. Both account
and project have system-assigned managed identities. Public network access is
disabled, while API keys and Microsoft Entra authentication are both enabled.

```hcl
module "foundry" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/ai-foundry"

  name                  = "example-foundry"
  resource_group_name   = "platform-rg"
  location              = "eastus"
  custom_subdomain_name = "example-foundry-unique"
  project               = { name = "example-project" }

  model_deployments = {
    chat = {
      model_format  = "OpenAI"
      model_name    = "gpt-4o"
      model_version = "2024-11-20"
      sku_name      = "GlobalStandard"
      capacity      = 1
    }
  }
  tags = { environment = "production" }
}
```

Replace the example account/subdomain with globally unique names and choose a
model version, SKU, capacity, and region supported by your subscription.
Deployments may incur costs and require model access and quota; this module does
not reserve quota or deploy agents. `capacity` is a positive integer in the
units of the chosen SKU (for many Azure OpenAI models, thousands of tokens per
minute). `version_upgrade_option` defaults to
`OnceNewDefaultVersionAvailable`; select `NoAutoUpgrade` or
`OnceCurrentVersionExpired` if needed. Changes in model availability and
retirement can affect deployability even with pinned versions.

## Private access

**The account is unreachable to clients until you separately configure a
private endpoint and private DNS.** This module does not create networking.
For example, use the existing private endpoint module with the account resource
ID and the `account` subresource:

```hcl
module "foundry_private_endpoint" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/private-endpoint"

  name                           = "foundry-pe"
  resource_group_name            = "network-rg"
  location                       = "eastus"
  subnet_id                      = var.private_endpoint_subnet_id
  private_connection_resource_id = module.foundry.id
  subresource_names              = ["account"]
  private_dns_zone_ids           = var.foundry_private_dns_zone_ids
}
```

Provide the applicable Foundry private DNS zones for your Azure cloud and
endpoints, link them to the client VNet, and configure DNS forwarding for
VPN/on-premises clients. Confirm the connection is approved and endpoint names
resolve to the private IP. See Microsoft's
[private networking guide](https://learn.microsoft.com/azure/foundry/how-to/configure-private-link)
and [private endpoint DNS reference](https://learn.microsoft.com/azure/private-link/private-endpoint-dns).
This only isolates **inbound** traffic; the module does not restrict Foundry's
outbound connections or set up Agent Service networking and dependencies.

## Authentication and state

API-key authentication is enabled as requested. Keys are not exposed as module
outputs; retrieve and rotate them through an authorized process and store them
in a secret manager, never in source control. The provider can store account
keys in Terraform state even when they are not output. Protect the state backend
and saved plans with encryption and restricted access. Entra users and
workloads also need appropriate Foundry RBAC role assignments; neither those
assignments nor access to other Azure resources are granted by this module.

## Inputs and outputs

Inputs: `name`, `resource_group_name`, `location`,
`custom_subdomain_name`, `project`, and nonempty `model_deployments`; `tags`
is optional. Outputs: `id`, `endpoint`, `principal_id`, `project_id`,
`project_endpoints`, `project_principal_id`, and `deployment_ids`.
Requires Terraform >= 1.6 and AzureRM >= 4.81, < 5.0.

## Verify

```sh
terraform init -backend=false
terraform validate
terraform test
```

Tests use a mocked AzureRM provider and Terraform >= 1.7. They do not create
Azure resources or verify real quota, networking, DNS, authentication, or model
availability.
