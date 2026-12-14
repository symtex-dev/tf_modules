# Private DNS zone

Creates a private DNS zone and optional VNet links, distinct from the existing
public DNS module. Requires Terraform >= 1.6 and AzureRM 5.x; configure the provider
in the caller.

```hcl
module "blob_dns" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/private-dns-zone"

  name                = "privatelink.blob.core.windows.net"
  resource_group_name = "platform-rg"
  virtual_network_links = {
    spoke = { virtual_network_id = module.spoke.vnet_id }
  }
}
```

Required inputs: `name`, `resource_group_name`. `virtual_network_links` defaults to
`{}` and takes stable link names mapped to `virtual_network_id` and optional
`registration_enabled` (default `false`). Keep auto-registration disabled for
Private Link zones. `tags` defaults to `{}`.

Outputs: `id`, `name`, `virtual_network_link_ids`. Pass `id` to a
[private endpoint](../private-endpoint/) to register its DNS records.
Use the zone name appropriate to the target service and cloud. Reuse an existing
zone instead of linking multiple zones with the same namespace to one VNet.
Custom/on-premises DNS clients may require forwarding through Azure DNS Private
Resolver or a DNS forwarder; VNet peering alone does not configure DNS forwarding.

Use the [DNS records module](../dns-records/) to add one or multiple record sets
to this zone by passing `zone = { id = module.blob_dns.id, type = "private" }`.
Avoid manually owning records already managed by private endpoint zone groups.

## AzureRM 5 migration

VNet links now use `private_dns_zone_id` instead of `private_dns_zone_name` and
`resource_group_name`. The module inputs and resource addresses are unchanged.
Upgrade the calling root's AzureRM constraint to 5.x and run
`terraform init -upgrade`, then inspect the plan before applying. Review the
provider's 5.x upgrade guide for other modules in that root. The composed
foundation module also requires 5.x; unrelated modules are not all migrated.
