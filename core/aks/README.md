# AKS

Creates AKS in an existing resource group and node subnet, with user-assigned
control-plane and kubelet identities, a subnet-scoped Network Contributor
assignment, and Managed Identity Operator on the kubelet identity for the
control-plane identity.
The subnet's VNet may be in a different resource group, but must use the same
subscription and region as the cluster. AKS creates its own node resource group.
No VNet, subnet, VPN, applications, ingress, or registry is created.

Private API access is the default. Microsoft Entra authentication and Azure RBAC
are enabled; local accounts are disabled. OIDC/workload identity is enabled,
but application federated credentials and permissions are configured separately.
No kubeconfig or credentials are exported.

```hcl
module "aks" {
  source = "git::https://github.com/<ORG>/<REPO>.git//core/aks"

  name                = "platform-aks"
  resource_group_name = "platform-rg"
  location            = "westeurope"
  subnet_id           = module.spoke.subnet_ids["aks"]
  tenant_id           = var.tenant_id
  system_node_pool    = { vm_size = "Standard_D4s_v5", node_count = 3 }
  pod_cidr            = "10.244.0.0/16"
  service_cidr        = "10.240.0.0/16"
  dns_service_ip      = "10.240.0.10"

  user_node_pools = {
    apps = { vm_size = "Standard_D4s_v5", node_count = 2 }
  }
  admin_principal_ids = { platform = var.admin_group_object_id }
  container_registries = {
    images = { id = var.registry_id }
  }
  tags = { environment = "production" }
}
```

## Network and access

Azure CNI Overlay is used with Azure network policy and Standard load-balancer
outbound access. Select non-overlapping pod, service, node, VPN, and connected
network ranges. DNS must be within the service CIDR. Reserve enough subnet
addresses and pod CIDR capacity for scaling and upgrades. NSGs, firewalls, and
routes must allow AKS-required traffic and outbound dependencies; this module
does not change them. This outbound mode is not a UDR/firewall-only setup.

A private cluster's system-managed private DNS zone is linked to the node VNet.
VPN clients and peered hub networks still need private API DNS resolution, such
as an Azure DNS Private Resolver or suitable DNS forwarder plus VNet links.
VPN connectivity alone is not sufficient. Do not use GatewaySubnet for nodes.

For public API access set `private_cluster_enabled = false` and provide
`api_server_authorized_ip_ranges`, e.g. `["203.0.113.42/32"]` (replace with your
actual egress IP). Empty ranges and `0.0.0.0/0` are rejected. This switch selects
one mode, not simultaneous private and public endpoints. Changing the mode may
replace the cluster; inspect the plan.

`admin_principal_ids` grants Azure Kubernetes Service RBAC Cluster Admin to
named principals at cluster scope. Empty means no admins are assigned by this
module. Users also need ARM permission to retrieve user credentials (for example
Azure Kubernetes Service Cluster User Role). Configure other roles separately.

```sh
az aks get-credentials --resource-group platform-rg --name platform-aks
kubelogin convert-kubeconfig -l azurecli
kubectl get nodes
```

The Terraform caller needs resource creation rights and role-assignment write
permission on the subnet, cluster, and any supplied registries. Role propagation
may delay provisioning; no fixed sleeps are used.

## Image pulls and operations

Registry roles are granted to the **kubelet** identity, not the control-plane
identity. Default `AcrPull` works for RBAC registries. For ABAC-enabled registries,
set `role_definition_name = "Container Registry Repository Reader"`; this grants
read across repositories at registry scope, without repository conditions.
Private registries additionally need working private DNS and network access.

Node pools use fixed counts, not autoscaling. System defaults to 3 nodes;
workload pools default to 1. Choose supported sizes, zones, quotas and Kubernetes
versions for your region. Standard tier is the default; Free is optional.
Plan upgrades and maintenance separately. Tags apply to configured cluster,
identity and pool resources, not every AKS-managed resource.

## Verification

```sh
terraform init -backend=false
terraform validate
terraform test
```

Tests require Terraform >= 1.7, use mocked providers, and do not deploy Azure
resources. They do not verify live DNS, connectivity, quota, or AKS availability.
