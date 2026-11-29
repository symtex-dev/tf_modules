variable "name" {
  description = "Foundry account name."
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "The Foundry account name must not be blank."
  }
}

variable "resource_group_name" {
  description = "Existing resource group name."
  type        = string
}

variable "location" {
  description = "Azure region supporting the selected models and deployment SKUs."
  type        = string
}

variable "custom_subdomain_name" {
  description = "Globally unique Foundry endpoint subdomain; changing it replaces the account."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}[a-zA-Z0-9]$", var.custom_subdomain_name))
    error_message = "The subdomain must be 2-64 letters, digits, or hyphens, beginning and ending with a letter or digit."
  }
}

variable "project" {
  description = "Foundry project to create within the account."
  type = object({
    name         = string
    display_name = optional(string)
    description  = optional(string)
  })

  validation {
    condition     = length(trimspace(var.project.name)) > 0
    error_message = "The project name must not be blank."
  }
}

variable "model_deployments" {
  description = "Model deployments keyed by Azure deployment name. Model and SKU availability, quota, and cost depend on region and subscription."
  type = map(object({
    model_format           = string
    model_name             = string
    model_version          = string
    sku_name               = string
    capacity               = number
    version_upgrade_option = optional(string, "OnceNewDefaultVersionAvailable")
  }))

  validation {
    condition = length(var.model_deployments) > 0 && alltrue([
      for name, deployment in var.model_deployments :
      length(trimspace(name)) > 0 &&
      length(trimspace(deployment.model_format)) > 0 &&
      length(trimspace(deployment.model_name)) > 0 &&
      length(trimspace(deployment.model_version)) > 0 &&
      length(trimspace(deployment.sku_name)) > 0 &&
      deployment.capacity > 0 && floor(deployment.capacity) == deployment.capacity &&
      contains(["OnceNewDefaultVersionAvailable", "OnceCurrentVersionExpired", "NoAutoUpgrade"], deployment.version_upgrade_option)
    ])
    error_message = "Provide at least one deployment with nonblank name, model and SKU fields, positive integer capacity, and a valid version upgrade option."
  }
}

variable "tags" {
  description = "Tags applied to the Foundry account and project."
  type        = map(string)
  default     = {}
}
