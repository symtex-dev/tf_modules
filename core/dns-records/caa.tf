resource "azurerm_dns_caa_record" "this" {
  for_each = local.private ? {} : var.caa_records

  name                = each.key
  zone_name           = local.zone_name
  resource_group_name = local.resource_group_name
  ttl                 = each.value.ttl
  tags                = var.tags

  dynamic "record" {
    for_each = each.value.records
    content {
      flags = record.value.flags
      tag   = record.value.tag
      value = record.value.value
    }
  }
}
