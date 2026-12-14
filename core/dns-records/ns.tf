resource "azurerm_dns_ns_record" "this" {
  for_each = local.private ? {} : var.ns_records

  name                = each.key
  zone_name           = local.zone_name
  resource_group_name = local.resource_group_name
  ttl                 = each.value.ttl
  records             = each.value.records
  tags                = var.tags
}
