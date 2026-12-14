# DNS records

Creates one or many record sets in an **existing public or private DNS zone**.
Requires Terraform >= 1.6 and AzureRM 5.x, configured in the calling root.
Use one module instance per zone; the zone may be created by another module.

Record types have their own files in this folder:

| Input | Public | Private | Value fields besides optional `ttl` |
| --- | --- | --- | --- |
| `a_records` | Yes | Yes | `records`: IPv4 address set |
| `aaaa_records` | Yes | Yes | `records`: IPv6 address set |
| `cname_records` | Yes | Yes | `record`: one target FQDN |
| `txt_records` | Yes | Yes | `values`: set of strings |
| `mx_records` | Yes | Yes | `records`: objects with `preference`, `exchange` |
| `srv_records` | Yes | Yes | `records`: objects with `priority`, `weight`, `port`, `target` |
| `ptr_records` | Yes | Yes | `records`: target FQDN set in a reverse zone |
| `caa_records` | Yes | No | `records`: objects with `flags`, `tag`, `value` |
| `ns_records` | Yes | No | `records`: child-zone nameserver set |

Azure manages the zone's SOA and apex NS records. Edit SOA through the zone
resource's `soa_record` block, not a separate record resource. This module does
not replace SOA or apex NS. Private DNS does not support custom NS or CAA records.
Public A, AAAA and CNAME also accept `target_resource_id` for Azure alias records
**instead of** literal `records`/`record`; aliases are not supported privately.

## Private zone: one or multiple records

```hcl
module "internal_dns" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/private-dns-zone"

  name                = "internal.example.com"
  resource_group_name = "dns-rg"
  virtual_network_links = {
    hub = { virtual_network_id = var.hub_vnet_id }
  }
}

module "internal_records" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/dns-records"

  zone = { id = module.internal_dns.id, type = "private" }
  a_records = {
    proxy = { records = ["10.0.1.4"] }
    api   = { records = ["10.0.1.5", "10.0.1.6"], ttl = 600 }
  }
  cname_records = {
    www = { record = "api.internal.example.com." }
  }
}
```

Each map key is the **relative DNS name**, not a full domain or arbitrary label.
For example `api` creates `api.internal.example.com`. To create just one record
set, supply one map entry. Several IPs in `records` belong to a single record
set. All input maps default to `{}`; omitted types create nothing. TTL defaults
to 300 seconds per record set. Optional `tags` apply to all sets.

## Public zone and other record types

```hcl
module "public_records" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/dns-records"

  zone = {
    type = "public"
    id   = var.public_dns_zone_id
  }
  a_records = {
    "@" = { records = ["192.0.2.10"] }
  }
  aaaa_records = {
    www = { records = ["2001:db8::1"] }
  }
  cname_records = {
    app = { record = "app.example.net." }
  }
  txt_records = {
    "@" = { values = ["v=spf1 -all", "verification=example"] }
  }
  mx_records = {
    "@" = { records = [{ preference = 10, exchange = "mail.example.net." }] }
  }
  srv_records = {
    "_ldap._tcp" = {
      records = [{ priority = 1, weight = 5, port = 389, target = "ldap.example.net." }]
    }
  }
  caa_records = {
    "@" = { records = [{ flags = 0, tag = "issue", value = "letsencrypt.org" }] }
  }
  ns_records = {
    child = { records = ["ns1.example.net.", "ns2.example.net."] }
  }
}
```

For PTR, use a separate module instance targeting an existing `in-addr.arpa` or
`ip6.arpa` reverse zone. For example, with zone `1.0.10.in-addr.arpa`:

```hcl
ptr_records = {
  "4" = { records = ["proxy.internal.example.com."] }
}
```

This maps `10.0.1.4` back to its hostname. Creating a reverse zone/record does
not itself establish public reverse-DNS delegation or configure Azure public
IP reverse DNS.

For multiple zones, call the module more than once, or use module `for_each`
with stable zone keys. `zone.type` and record map keys must be known during
planning; zone IDs may come from resource/module outputs.

## Ownership and outputs

Outputs `ids` and `fqdns` are nested maps: record type, then relative name
(e.g. `module.internal_records.ids.A.proxy`). Unsupported/omitted types are empty
maps. A CNAME cannot coexist with another record type at the same name or at
the apex (`@`). The module rejects conflicting names and private CAA/NS inputs.

The caller needs DNS Zone Contributor for public zones or Private DNS Zone
Contributor for private zones (or equivalent rights). Public zones also require
registrar/parent delegation. Private resolution requires VNet links and, for
VPN/on-premises clients, appropriate DNS forwarding.

Import existing record sets before managing them here. Do not manage the same
set in multiple modules, private endpoint DNS zone groups, or auto-registration.
Updates manage the entire set: omitted values in a managed set are removed.

## Verification

```sh
terraform init -backend=false
terraform validate
terraform test
```

Mock-provider tests require Terraform >= 1.7 and do not deploy Azure resources
or check live DNS resolution.
