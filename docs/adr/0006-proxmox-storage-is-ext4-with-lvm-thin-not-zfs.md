# 0006. Proxmox storage is ext4 with LVM-thin, not ZFS

- Status: Accepted
- Date: 2026-10-19

## Context

The first Proxmox host has a single consumer SATA SSD. The installer offers ZFS or ext4/xfs with LVM-thin for the VM disks.

## Options considered

- **ext4 + LVM-thin**: thin-provisioned VM disks and snapshots with little write overhead. Chosen.
- **ZFS**: checksums, compression and replication, but write amplification that a consumer QLC SSD does not take well.

Other options were not recorded when the decision was made.

## Decision

Proxmox hosts use ext4 for the system and LVM-thin (`local-lvm`) for VM disks. The second node was installed the same way.

## Consequences

- Less wear and less memory use on consumer SSDs.
- No ZFS replication between nodes: storage stays local to each node, and moving a VM copies its disk (live migration with local disks).
- Revisit with datacenter SSDs or when shared or replicated storage becomes a need.

## Sources

- README, "Design decisions", added in [`README added`](https://github.com/Karppimc/homelab-platform/commit/df6462f) (2026-10-19)
- [#58](https://github.com/Karppimc/homelab-platform/issues/58): the second node installed with ext4 + LVM-thin like the first
