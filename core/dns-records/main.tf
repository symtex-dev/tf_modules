locals {
  private             = var.zone.type == "private"
  zone_name           = element(reverse(split("/", var.zone.id)), 0)
  resource_group_name = split("/", var.zone.id)[4]

  record_sets = {
    A     = merge(azurerm_dns_a_record.this, azurerm_private_dns_a_record.this)
    AAAA  = merge(azurerm_dns_aaaa_record.this, azurerm_private_dns_aaaa_record.this)
    CNAME = merge(azurerm_dns_cname_record.this, azurerm_private_dns_cname_record.this)
    TXT   = merge(azurerm_dns_txt_record.this, azurerm_private_dns_txt_record.this)
    MX    = merge(azurerm_dns_mx_record.this, azurerm_private_dns_mx_record.this)
    SRV   = merge(azurerm_dns_srv_record.this, azurerm_private_dns_srv_record.this)
    PTR   = merge(azurerm_dns_ptr_record.this, azurerm_private_dns_ptr_record.this)
    CAA   = azurerm_dns_caa_record.this
    NS    = azurerm_dns_ns_record.this
  }
}
