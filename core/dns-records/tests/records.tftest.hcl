mock_provider "azurerm" {}

variables {
  zone = {
    type = "public"
    id   = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/dns-rg/providers/Microsoft.Network/dnsZones/example.com"
  }
  a_records = {
    api = { records = ["192.0.2.10", "192.0.2.11"], ttl = 600 }
    web = { records = ["192.0.2.12"] }
  }
  aaaa_records  = { api = { records = ["2001:db8::1"] } }
  cname_records = { www = { record = "web.example.com." } }
  txt_records   = { "@" = { values = ["one", "two"] } }
  mx_records    = { "@" = { records = [{ preference = 10, exchange = "mail.example.com." }] } }
  srv_records   = { "_ldap._tcp" = { records = [{ priority = 1, weight = 5, port = 389, target = "ldap.example.com." }] } }
  ptr_records   = { "10" = { records = ["api.example.com."] } }
  tags          = { environment = "test" }
}

run "public_record_types" {
  command = apply

  variables {
    caa_records = { "@" = { records = [{ flags = 0, tag = "issue", value = "letsencrypt.org" }] } }
    ns_records  = { child = { records = ["ns1.example.net.", "ns2.example.net."] } }
  }

  assert {
    condition = (
      length(azurerm_dns_a_record.this) == 2 &&
      length(azurerm_private_dns_a_record.this) == 0 &&
      length(azurerm_dns_a_record.this["api"].records) == 2 &&
      azurerm_dns_a_record.this["api"].ttl == 600 &&
      azurerm_dns_a_record.this["web"].ttl == 300 &&
      azurerm_dns_a_record.this["api"].resource_group_name == "dns-rg" &&
      azurerm_dns_a_record.this["api"].zone_name == "example.com" &&
      azurerm_dns_a_record.this["api"].tags["environment"] == "test" &&
      azurerm_dns_cname_record.this["www"].record == "web.example.com." &&
      one(azurerm_dns_aaaa_record.this["api"].records) == "2001:db8::1"
    )
    error_message = "Public records must preserve zone, values, TTLs and tags."
  }

  assert {
    condition = (
      length(azurerm_dns_txt_record.this["@"].record) == 2 &&
      one(azurerm_dns_mx_record.this["@"].record).preference == "10" &&
      one(azurerm_dns_srv_record.this["_ldap._tcp"].record).port == 389 &&
      one(azurerm_dns_ptr_record.this["10"].records) == "api.example.com." &&
      one(azurerm_dns_caa_record.this["@"].record).value == "letsencrypt.org" &&
      length(azurerm_dns_ns_record.this["child"].records) == 2 &&
      length(output.ids) == 9 &&
      output.ids.A.api == azurerm_dns_a_record.this["api"].id &&
      output.fqdns.CNAME.www == azurerm_dns_cname_record.this["www"].fqdn
    )
    error_message = "All public record types and grouped outputs must be supported."
  }
}

run "private_record_types" {
  command = apply

  variables {
    zone = {
      type = "private"
      id   = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/dns-rg/providers/Microsoft.Network/privateDnsZones/internal.example.com"
    }
  }

  assert {
    condition = (
      length(azurerm_dns_a_record.this) == 0 &&
      length(azurerm_private_dns_a_record.this) == 2 &&
      azurerm_private_dns_a_record.this["api"].private_dns_zone_id == var.zone.id &&
      azurerm_private_dns_a_record.this["api"].ttl == 600 &&
      length(azurerm_private_dns_a_record.this["api"].records) == 2 &&
      one(azurerm_private_dns_aaaa_record.this["api"].records) == "2001:db8::1" &&
      azurerm_private_dns_cname_record.this["www"].record == "web.example.com." &&
      length(azurerm_private_dns_txt_record.this["@"].record) == 2 &&
      one(azurerm_private_dns_mx_record.this["@"].record).exchange == "mail.example.com." &&
      one(azurerm_private_dns_srv_record.this["_ldap._tcp"].record).target == "ldap.example.com." &&
      one(azurerm_private_dns_ptr_record.this["10"].records) == "api.example.com." &&
      output.ids.A.api == azurerm_private_dns_a_record.this["api"].id
    )
    error_message = "All private record types must use the AzureRM 5 private zone ID schema."
  }
}

run "public_alias" {
  command = plan

  variables {
    a_records = {
      alias = { target_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/network-rg/providers/Microsoft.Network/publicIPAddresses/web" }
    }
  }

  assert {
    condition     = azurerm_dns_a_record.this["alias"].target_resource_id == var.a_records["alias"].target_resource_id
    error_message = "Public A aliases must retain their target resource ID."
  }
}

run "empty_record_maps" {
  command = plan

  variables {
    a_records     = {}
    aaaa_records  = {}
    cname_records = {}
    txt_records   = {}
    mx_records    = {}
    srv_records   = {}
    ptr_records   = {}
  }

  assert {
    condition     = alltrue([for records in values(output.ids) : length(records) == 0])
    error_message = "Empty inputs must create no record sets."
  }
}

run "single_record_set" {
  command = plan

  variables {
    a_records     = { proxy = { records = ["10.0.1.4"] } }
    aaaa_records  = {}
    cname_records = {}
    txt_records   = {}
    mx_records    = {}
    srv_records   = {}
    ptr_records   = {}
  }

  assert {
    condition = (
      length(azurerm_dns_a_record.this) == 1 &&
      one(azurerm_dns_a_record.this["proxy"].records) == "10.0.1.4" &&
      sum([for records in values(output.ids) : length(records)]) == 1
    )
    error_message = "A single supplied entry must create exactly one record set."
  }
}

run "reject_private_public_only_records" {
  command = plan

  variables {
    zone = {
      type = "private"
      id   = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/dns-rg/providers/Microsoft.Network/privateDnsZones/internal.example.com"
    }
    ns_records = { child = { records = ["ns1.example.com."] } }
  }

  expect_failures = [output.ids]
}

run "reject_cname_conflict" {
  command = plan

  variables {
    cname_records = { api = { record = "elsewhere.example.com." } }
  }

  expect_failures = [output.ids]
}

run "reject_apex_cname" {
  command = plan

  variables {
    cname_records = { "@" = { record = "elsewhere.example.com." } }
  }

  expect_failures = [var.cname_records]
}
