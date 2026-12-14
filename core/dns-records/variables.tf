variable "zone" {
  description = "Existing DNS zone ID and type (public or private). Use one module instance per zone."
  type = object({
    id   = string
    type = optional(string, "private")
  })

  validation {
    condition = (
      contains(["public", "private"], var.zone.type) &&
      can(regex(
        "(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft.Network/${var.zone.type == "private" ? "privateDnsZones" : "dnsZones"}/[^/]+$",
        var.zone.id
      ))
    )
    error_message = "Supply a public or private DNS zone resource ID matching zone.type."
  }
}

variable "a_records" {
  description = "A record sets keyed by relative DNS name. Supply IPv4 records or, for public zones only, target_resource_id."
  type = map(object({
    ttl                = optional(number, 300)
    records            = optional(set(string))
    target_resource_id = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for record in values(var.a_records) :
      (record.records != null) != (record.target_resource_id != null)
    ])
    error_message = "Each A record set must supply exactly one of records and target_resource_id."
  }
}

variable "aaaa_records" {
  description = "AAAA record sets keyed by relative DNS name. Supply IPv6 records or, for public zones only, target_resource_id."
  type = map(object({
    ttl                = optional(number, 300)
    records            = optional(set(string))
    target_resource_id = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for record in values(var.aaaa_records) :
      (record.records != null) != (record.target_resource_id != null)
    ])
    error_message = "Each AAAA record set must supply exactly one of records and target_resource_id."
  }
}

variable "cname_records" {
  description = "CNAME record sets keyed by relative DNS name. Supply a target FQDN in record or, for public zones only, target_resource_id."
  type = map(object({
    ttl                = optional(number, 300)
    record             = optional(string)
    target_resource_id = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for name, record in var.cname_records :
      name != "@" && ((record.record != null) != (record.target_resource_id != null))
    ])
    error_message = "CNAMEs cannot use the zone apex (@) and require exactly one of record and target_resource_id."
  }
}

variable "txt_records" {
  description = "TXT record sets keyed by relative name, each with one or more string values."
  type = map(object({
    ttl    = optional(number, 300)
    values = set(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for record in values(var.txt_records) : length(record.values) > 0])
    error_message = "Each TXT record set requires at least one value."
  }
}

variable "mx_records" {
  description = "MX record sets keyed by relative name, with preference/exchange entries."
  type = map(object({
    ttl = optional(number, 300)
    records = set(object({
      preference = number
      exchange   = string
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for record in values(var.mx_records) : length(record.records) > 0])
    error_message = "Each MX record set requires at least one entry."
  }
}

variable "srv_records" {
  description = "SRV record sets keyed by relative name (e.g. _ldap._tcp), with priority/weight/port/target entries."
  type = map(object({
    ttl = optional(number, 300)
    records = set(object({
      priority = number
      weight   = number
      port     = number
      target   = string
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for record in values(var.srv_records) : length(record.records) > 0])
    error_message = "Each SRV record set requires at least one entry."
  }
}

variable "ptr_records" {
  description = "PTR record sets keyed by relative name in an existing reverse DNS zone."
  type = map(object({
    ttl     = optional(number, 300)
    records = set(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for record in values(var.ptr_records) : length(record.records) > 0])
    error_message = "Each PTR record set requires at least one target FQDN."
  }
}

variable "caa_records" {
  description = "Public-only CAA record sets keyed by relative name."
  type = map(object({
    ttl = optional(number, 300)
    records = set(object({
      flags = number
      tag   = string
      value = string
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for record in values(var.caa_records) : length(record.records) > 0])
    error_message = "Each CAA record set requires at least one entry."
  }
}

variable "ns_records" {
  description = "Public-only NS delegations keyed by relative child-zone name, not the zone apex."
  type = map(object({
    ttl     = optional(number, 300)
    records = set(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for name, record in var.ns_records : name != "@" && length(record.records) > 0])
    error_message = "NS delegations require at least one nameserver and cannot replace the Azure-managed apex NS set."
  }
}

variable "tags" {
  description = "Tags applied to all managed record sets."
  type        = map(string)
  default     = {}
}
