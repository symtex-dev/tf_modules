variable "name" {
  description = "AKS name and DNS prefix."
  type        = string
}

variable "resource_group_name" {
  description = "Existing resource group for AKS and its control-plane identity."
  type        = string
}

variable "location" {
  description = "Azure region; must match the existing subnet's VNet region."
  type        = string
}

variable "subnet_id" {
  description = "Existing AKS node subnet resource ID, which may be in another resource group."
  type        = string
}

variable "tenant_id" {
  description = "Microsoft Entra tenant ID for cluster authentication."
  type        = string
}

variable "kubernetes_version" {
  description = "Optional supported Kubernetes version. Null lets Azure choose its default."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "AKS control-plane tier; Standard provides the uptime SLA."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Free", "Standard"], var.sku_tier)
    error_message = "Choose Free or Standard."
  }
}

variable "private_cluster_enabled" {
  description = "Use a private API endpoint and an AKS-managed private DNS zone."
  type        = bool
  default     = true
}

variable "api_server_authorized_ip_ranges" {
  description = "Allowed public API source IPv4 CIDRs. Required for public clusters; leave empty for private clusters."
  type        = set(string)
  default     = []

  validation {
    condition = alltrue([
      for prefix in var.api_server_authorized_ip_ranges :
      can(cidrnetmask(prefix)) && prefix != "0.0.0.0/0"
    ])
    error_message = "Use valid IPv4 CIDRs, not unrestricted 0.0.0.0/0."
  }
}

variable "system_node_pool" {
  description = "Linux system pool settings. Choose a supported size (at least 4 vCPU/4 GiB); use at least 3 nodes for production."
  type = object({
    vm_size         = string
    node_count      = optional(number, 3)
    max_pods        = optional(number, 30)
    os_disk_size_gb = optional(number, 128)
    zones           = optional(list(string), [])
  })

  validation {
    condition     = var.system_node_pool.node_count >= 1 && floor(var.system_node_pool.node_count) == var.system_node_pool.node_count
    error_message = "The system node count must be a positive integer."
  }
}

variable "user_node_pools" {
  description = "Optional Linux workload pools keyed by stable pool names, with fixed node counts."
  type = map(object({
    vm_size         = string
    node_count      = optional(number, 1)
    max_pods        = optional(number, 30)
    os_disk_size_gb = optional(number, 128)
    zones           = optional(list(string), [])
    node_labels     = optional(map(string), {})
    node_taints     = optional(list(string), [])
  }))
  default = {}

  validation {
    condition = alltrue([
      for name, pool in var.user_node_pools :
      can(regex("^[a-z][a-z0-9]{0,11}$", name)) &&
      name != "system" &&
      pool.node_count >= 1 && floor(pool.node_count) == pool.node_count
    ])
    error_message = "Pool names must be 1-12 lowercase alphanumeric characters starting with a letter, not system; node counts must be positive integers."
  }
}

variable "pod_cidr" {
  description = "Azure CNI Overlay IPv4 pod CIDR; must not overlap services, VNet, VPN, or connected networks."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.pod_cidr))
    error_message = "Provide a valid IPv4 pod CIDR."
  }
}

variable "service_cidr" {
  description = "IPv4 Kubernetes service CIDR; must not overlap pods, VNet, VPN, or connected networks."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.service_cidr))
    error_message = "Provide a valid IPv4 service CIDR."
  }
}

variable "dns_service_ip" {
  description = "DNS service IPv4 address inside service_cidr; not its first address."
  type        = string
}

variable "container_registries" {
  description = "Existing ACR registries keyed by stable names. Use AcrPull for RBAC mode or Container Registry Repository Reader for ABAC mode."
  type = map(object({
    id                   = string
    role_definition_name = optional(string, "AcrPull")
  }))
  default = {}

  validation {
    condition = alltrue([
      for registry in values(var.container_registries) :
      contains(["AcrPull", "Container Registry Repository Reader"], registry.role_definition_name)
    ])
    error_message = "Choose AcrPull or Container Registry Repository Reader for registry pull access."
  }
}

variable "admin_principal_ids" {
  description = "Entra object IDs keyed by stable names to grant AKS RBAC Cluster Admin at cluster scope. Prefer security groups."
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags for the cluster, identities, and node pools."
  type        = map(string)
  default     = {}
}
