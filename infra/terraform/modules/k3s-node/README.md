# k3s-node

Creates one k3s node as a Proxmox VM cloned from a cloud-init template.

The VM gets a static IPv4 address, one user with an SSH key (through cloud-init), the QEMU guest agent enabled and the tags `terraform`, `k3s` and its role. The module creates the VM only: k3s itself is installed by Ansible.

## Placement and migration

- `node_name` is the Proxmox node the VM runs on. Changing it **migrates** the VM (`migrate = true`): the disk, and everything on it, moves with the VM. The provider's default would destroy and re-create it.
- The template lives on one node (`template_node_name`). A VM for another node is cloned on the template's node and then migrated, because Proxmox cannot clone across nodes from non-shared storage such as `local-lvm`. No copy of the template is needed on the other nodes.
- Changes to the `clone` block are ignored (`lifecycle.ignore_changes`): its attributes force a replacement, and they only matter when the VM is created. Changing `template_id` or `template_node_name` therefore affects new VMs only.
- The provider migrates a running VM online. That works between hosts with different CPUs only when `cpu_type` is a model both support (e.g. `x86-64-v3`); with `"host"`, shut the VM down first so the migration runs offline.

## Changes that need a reboot

The module sets `reboot_after_update = false`: an apply never reboots a VM. A change that needs a restart (such as `cpu_type`) is stored as a pending Proxmox change, and the provider prints a warning. Drain the k3s node, reboot the VM from Proxmox (the UI's Reboot or `qm reboot <id>`; a reboot inside the guest does not apply pending changes), then uncordon it. One node at a time, the control plane last.

## Usage

```hcl
module "k3s_node" {
  source = "../modules/k3s-node" # path from the calling configuration

  name  = "k3s-worker-1"
  vm_id = 211
  role  = "worker"

  node_name          = "pve2"
  datastore_id       = "local-lvm"
  template_id        = 9000
  template_node_name = "pve"

  ip                    = "192.168.1.231"
  network_prefix_length = 24
  gateway               = "192.168.1.1"
  dns_servers           = ["192.168.1.1"]

  cores    = 3
  cpu_type = "x86-64-v3"
  memory   = 4096
  disk     = 50

  username       = "santeri"
  ssh_public_key = file(pathexpand("~/.ssh/id_ed25519.pub"))
}
```

For several nodes, call the module with `for_each` over a map of nodes, as `infra/terraform/proxmox/main.tf` does.

The module has no `provider` block: the calling configuration configures `bpg/proxmox`.

## Requirements

| Name | Version |
|---|---|
| Terraform | `~> 1.16` |
| `bpg/proxmox` | `~> 0.117` |

## Inputs

All inputs are required: the module has no defaults, so nothing about the environment is assumed.

| Name | Description | Type | Validation |
|---|---|---|---|
| `name` | Name of the VM, also its hostname. | `string` | kebab-case, starts with a letter |
| `vm_id` | Proxmox VM ID of the node. Must be unique in the Proxmox cluster. | `number` | whole number, 100–999999999 |
| `role` | Role of the node in the k3s cluster, added to the VM as a tag. | `string` | `control-plane` or `worker` |
| `node_name` | Name of the Proxmox node the VM is created on. Changing it migrates the VM. | `string` | valid host name |
| `datastore_id` | Proxmox datastore that holds both the VM disk and the cloud-init drive. | `string` | not empty |
| `template_id` | VM ID of the cloud-init template the VM is cloned from. | `number` | whole number, 100–999999999 |
| `template_node_name` | Name of the Proxmox node that holds the template. When it differs from `node_name`, the VM is cloned there and migrated to `node_name`. | `string` | valid host name |
| `ip` | Static IPv4 address of the VM, without a prefix length. | `string` | valid IPv4 address |
| `network_prefix_length` | Prefix length of the subnet the VM is in (24 means /24). | `number` | whole number, 1–32 |
| `gateway` | IPv4 address of the default gateway of the VM. | `string` | valid IPv4 address |
| `dns_servers` | IPv4 addresses of the DNS servers the VM uses. | `list(string)` | non-empty, valid IPv4 addresses |
| `cores` | Number of CPU cores of the VM. | `number` | whole number, at least 1 |
| `cpu_type` | QEMU CPU model of the VM. A model both Proxmox nodes support (not `host`) lets the VM live-migrate between nodes with different CPUs. | `string` | QEMU CPU model name |
| `memory` | Memory of the VM in MB. | `number` | whole number, at least 1024 |
| `disk` | Size of the VM disk in GB. | `number` | whole number, at least 10 |
| `username` | Name of the user that cloud-init creates on the VM. | `string` | valid Linux user name |
| `ssh_public_key` | SSH public key (the key itself, not a path) that cloud-init installs for the user. | `string` | OpenSSH public key format |

## Outputs

| Name | Description |
|---|---|
| `name` | Name of the VM. |
| `vm_id` | Proxmox VM ID of the node. |
| `ipv4_address` | Static IPv4 address of the VM, without a prefix length. |
