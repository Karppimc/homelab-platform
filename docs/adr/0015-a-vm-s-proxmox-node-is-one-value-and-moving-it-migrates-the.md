# 0015. A VM's Proxmox node is one value and moving it migrates the VM

- Status: Accepted
- Date: 2026-12-05

## Context

With two nodes, VMs had to be placed and sometimes moved. The bpg provider re-creates a VM when its node changes, unless told to migrate, and a re-created worker loses its local volumes (Prometheus, Loki).

## Options considered

- **`node_name` per VM in `k3s_nodes` and `migrate = true`**: a change moves the VM with its disk. The template stays on one node; VMs for the other node are cloned there and migrated, and changes to the `clone` block are ignored because its attributes force a replacement. Chosen.
- **Move VMs by hand with `qm migrate`** and fix the code afterwards: the provider might not find the VM and plan a re-creation. Rejected.

## Decision

Each VM names its Proxmox node; changing it is a migration, never a re-creation.

## Consequences

- Moving a VM is a one-line change reviewed in a plan.
- `lifecycle.ignore_changes = [clone]` means template changes only affect new VMs.
- A move outside Terraform must end where `node_name` says.

## Sources

- [#59](https://github.com/Karppimc/homelab-platform/issues/59), the plan comment on it, and [#61](https://github.com/Karppimc/homelab-platform/pull/61)
