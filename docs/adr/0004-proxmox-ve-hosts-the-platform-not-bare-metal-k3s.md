# 0004. Proxmox VE hosts the platform, not bare-metal k3s

- Status: Accepted
- Date: 2026-10-19

## Context

The platform needs Kubernetes nodes on a few repurposed machines, and the nodes must be reproducible: destroyed and rebuilt from code, without reinstalling the hardware. A hypervisor also leaves room for VMs that are not Kubernetes nodes.

## Options considered

- **Proxmox VE with k3s in VMs**: Terraform can create and destroy the nodes through the Proxmox API, so a rebuild takes minutes. Chosen.
- **k3s on bare metal**: no virtualization overhead, but every rebuild means reinstalling a machine, and one machine is one node.

Other options were not recorded when the decision was made.

## Decision

The k3s nodes are Proxmox VMs created by Terraform; the hardware runs Proxmox VE only.

## Consequences

- The cluster can be destroyed and rebuilt in minutes, and other VMs (the Proxmox Backup Server) share the hardware.
- The hypervisor costs memory on hosts with 16 GB: about 2 GB per host stays outside the VM budget.
- Proxmox itself becomes something to run: upgrades, quorum and host configuration (ADR on the Proxmox hosts and Ansible).

## Sources

- README, "Design decisions", added in [`README added`](https://github.com/Karppimc/homelab-platform/commit/df6462f) (2026-10-19)
- [`feat(infra): proxmox provider and test VM`](https://github.com/Karppimc/homelab-platform/commit/1d47315)
