# 0013. The tie-breaker favours the node with the VMs

- Status: Accepted
- Date: 2026-12-05

## Context

With two nodes and a QDevice, a network split between the nodes leaves both still able to reach the Pi. The QDevice algorithm decides which side keeps quorum.

## Options considered

- **`ffsplit` with the lowest node ID as tie-breaker**: `pve` (node ID 1) wins a split. Chosen because `pve` runs the k3s control plane and most VMs.
- The default was kept because it already points at `pve`; other tie-breakers were not weighed.

## Decision

The QDevice uses `ffsplit` with the lowest-node-ID tie-breaker, so `pve` keeps quorum in a split.

## Consequences

- In a split, the side with the control plane stays writable.
- If the control plane moves to `pve2` for good, revisit the tie-breaker.

## Sources

- [#58](https://github.com/Karppimc/homelab-platform/issues/58), [#60](https://github.com/Karppimc/homelab-platform/pull/60)
