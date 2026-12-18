# 0014. Segmentation offloads are off on the I219-LM NIC

- Status: Accepted
- Date: 2026-12-05

## Context

The ThinkCentre's Intel I219-LM uses the e1000e driver, which is known to report "Detected Hardware Unit Hang" under load with TCP segmentation offload on. A hung NIC drops the node out of the cluster.

## Options considered

- **Turn off TSO, GSO and GRO** on `nic0` at every boot (`post-up ethtool` in `/etc/network/interfaces`). Chosen: at 1 Gbit/s the CPU cost is small.
- **Wait for the hang to appear** and fix it then: it would show up first as the cluster losing a node.

## Decision

`pve2`'s `nic0` runs with TSO, GSO and GRO off, set at boot and managed by the Ansible role `proxmox_host` for hosts that list the NIC.

## Consequences

- The known hang is avoided before it happens.
- A little more CPU on network-heavy work (live migration, backups).
- Revisit with a different NIC or a driver that fixes the bug.

## Sources

- [#58](https://github.com/Karppimc/homelab-platform/issues/58), [#60](https://github.com/Karppimc/homelab-platform/pull/60), and the role in [#76](https://github.com/Karppimc/homelab-platform/pull/76)
