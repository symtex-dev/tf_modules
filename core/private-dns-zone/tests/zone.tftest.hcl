mock_provider "azurerm" {
  mock_resource "azurerm_private_dns_zone" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/dns-rg/providers/Microsoft.Network/privateDnsZones/internal.example.com"
    }
  }
}

variables {
  name                = "internal.example.com"
  resource_group_name = "dns-rg"
}

run "zone_without_links" {
  command = plan

  assert {
    condition     = length(azurerm_private_dns_zone_virtual_network_link.this) == 0
    error_message = "Links must remain optional."
  }
}

run "zone_links_by_id" {
  command = apply

  variables {
    virtual_network_links = {
      hub = {
        virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/network-rg/providers/Microsoft.Network/virtualNetworks/hub"
      }
    }
  }

  assert {
    condition = (
      azurerm_private_dns_zone_virtual_network_link.this["hub"].private_dns_zone_id == output.id &&
      !azurerm_private_dns_zone_virtual_network_link.this["hub"].registration_enabled &&
      azurerm_private_dns_zone_virtual_network_link.this["hub"].virtual_network_id == var.virtual_network_links["hub"].virtual_network_id
    )
    error_message = "AzureRM 5 links must use the created zone's ID and preserve registration and VNet settings."
  }
}
