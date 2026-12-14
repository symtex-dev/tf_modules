resource "azurerm_dns_aaaa_record" "this" {
  for_each = local.private ? {} : var.aaaa_records

  name                = each.key
  zone_name           = local.zone_name
  resource_group_name = local.resource_group_name
  ttl                 = each.value.ttl
  records             = each.value.records
  target_resource_id  = each.value.target_resource_id
  tags                = var.tags
}

resource "azurerm_private_dns_aaaa_record" "this" {
  for_each = local.private ? var.aaaa_records : {}

  name                = each.key
  private_dns_zone_id = var.zone.id
  ttl                 = each.value.ttl
  records             = each.value.records
  tags                = var.tags
}
