# 0017. An apply never reboots a node

- Status: Accepted
- Date: 2026-12-06

## Context

The bpg provider reboots a VM by default when a change needs it (`reboot_after_update`, default true). The CPU change touched all three k3s VMs: one apply would have restarted the whole cluster at once.

## Options considered

- **`reboot_after_update = false`** in the module: the change waits as a pending Proxmox change, rolled out one drained node at a time. Chosen.
- **`terraform apply -target` per VM** with reboots allowed: no drain before the reboot, and `-target` is meant for emergencies. Rejected.

## Decision

Terraform never reboots a k3s VM; changes that need a restart are rolled out node by node (drain, `qm reboot`, uncordon).

## Consequences

- No surprise restarts of the cluster from an apply.
- A pending change is easy to forget: the apply prints a warning, and the procedure is in CLAUDE.md.

## Sources

- [#67](https://github.com/Karppimc/homelab-platform/issues/67), [#74](https://github.com/Karppimc/homelab-platform/pull/74)
