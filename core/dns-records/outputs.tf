output "ids" {
  description = "Record set IDs grouped by uppercase record type, then relative DNS name."
  value = {
    for type, records in local.record_sets : type => {
      for name, record in records : name => record.id
    }
  }

  precondition {
    condition     = !local.private || (length(var.caa_records) == 0 && length(var.ns_records) == 0)
    error_message = "Azure Private DNS does not support custom CAA or NS record sets."
  }

  precondition {
    condition = !local.private || alltrue(concat(
      [for record in values(var.a_records) : record.target_resource_id == null],
      [for record in values(var.aaaa_records) : record.target_resource_id == null],
      [for record in values(var.cname_records) : record.target_resource_id == null]
    ))
    error_message = "Alias target_resource_id is supported only in public DNS zones."
  }

  precondition {
    condition = length(setintersection(
      toset([for name in keys(var.cname_records) : lower(name)]),
      toset([for name in concat(
        keys(var.a_records), keys(var.aaaa_records), keys(var.txt_records),
        keys(var.mx_records), keys(var.srv_records), keys(var.ptr_records),
        keys(var.caa_records), keys(var.ns_records)
      ) : lower(name)])
    )) == 0
    error_message = "A CNAME cannot coexist with another record type at the same name."
  }
}

output "fqdns" {
  description = "Record FQDNs grouped by uppercase record type, then relative DNS name."
  value = {
    for type, records in local.record_sets : type => {
      for name, record in records : name => record.fqdn
    }
  }
}
