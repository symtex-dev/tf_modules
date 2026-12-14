resource "azurerm_dns_mx_record" "this" {
  for_each = local.private ? {} : var.mx_records

  name                = each.key
  zone_name           = local.zone_name
  resource_group_name = local.resource_group_name
  ttl                 = each.value.ttl
  tags                = var.tags

  dynamic "record" {
    for_each = each.value.records
    content {
      preference = tostring(record.value.preference)
      exchange   = record.value.exchange
    }
  }
}

resource "azurerm_private_dns_mx_record" "this" {
  for_each = local.private ? var.mx_records : {}

  name                = each.key
  private_dns_zone_id = var.zone.id
  ttl                 = each.value.ttl
  tags                = var.tags

  dynamic "record" {
    for_each = each.value.records
    content {
      preference = record.value.preference
      exchange   = record.value.exchange
    }
  }
}
