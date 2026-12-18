# 0046. Proxmox Backup Server backs up the VMs

- Status: Accepted
- Date: 2026-12-05

## Context

Nothing backed up the VMs. In December 2026 a 9.5-day shutdown deleted Prometheus's whole history at start, and nothing could restore it. A spare HDD was available over USB on `pve2`.

## Options considered

- **Proxmox Backup Server** as its own VM: incremental, deduplicated backups, so a nightly run adds only changed chunks to a slow USB disk; scheduled verify and server-side prune. Chosen.
- **`vzdump` files to an NFS share**: simpler, but every disk is copied in full each night and there is no built-in verify.
- **PBS installed on the hypervisor**: lighter, but mixes roles on the host. Rejected.

## Decision

PBS runs as VM 300 on `pve2`; the k3s VMs are backed up nightly and the template weekly, with prune, garbage collection and verify on the server.

## Consequences

- Backups are small, checked and restorable: a worker and the control plane were restored in tests.
- Backups stay on site on one disk, and the PBS VM itself is not backed up.
- PBS depends on `pve2`: when `pve2` was suspended for three days, every backup failed.

## Sources

- [#62](https://github.com/Karppimc/homelab-platform/issues/62), the plan comment on it, [#63](https://github.com/Karppimc/homelab-platform/pull/63), [#64](https://github.com/Karppimc/homelab-platform/pull/64)
