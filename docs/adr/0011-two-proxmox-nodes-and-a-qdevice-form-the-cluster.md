# 0011. Two Proxmox nodes and a QDevice form the cluster

- Status: Accepted
- Date: 2026-12-05

## Context

A second machine (ThinkCentre M920q) joined the Y50-70. Corosync needs a majority of votes: two nodes have two votes, so losing either one leaves the other without quorum, with `/etc/pve` read-only.

## Options considered

- **Two nodes and a QDevice** on the existing Raspberry Pi: the third vote for a few megabytes of RAM. Chosen.
- **A third node**: more capacity, but more hardware and power.
- **Two nodes alone** (with `pvecm expected 1` in an emergency): no automatic quorum after a node loss.

## Decision

The cluster `homelab` has two Proxmox nodes and a QDevice (`corosync-qnetd` on the Pi) as the third vote.

## Consequences

- Any one of the three can be down; the cluster keeps quorum. Tested with `pve2` shut down.
- The spare vote depends on the production Pi; updating the Pi costs the cluster that vote for a while (an alert fires after 10 minutes).
- With an odd number of nodes the QDevice should go (CLAUDE.md, "Adding a Proxmox node").

## Sources

- [#58](https://github.com/Karppimc/homelab-platform/issues/58), [#60](https://github.com/Karppimc/homelab-platform/pull/60)
