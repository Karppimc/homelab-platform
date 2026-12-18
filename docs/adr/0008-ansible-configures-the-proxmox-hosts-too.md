# 0008. Ansible configures the Proxmox hosts too

- Status: Accepted
- Date: 2026-12-06

## Context

The Proxmox hosts were set up by hand: package repositories, a NIC workaround on `pve2`, the QDevice client. Proxmox keeps cluster settings in the shared `/etc/pve`, but these per-host settings were only in a runbook, so a rebuilt or new node depended on repeating them correctly.

## Options considered

- **An Ansible role (`proxmox_host`) and playbook** for what is not in `/etc/pve`, run as root with a dedicated key in the cluster-wide `authorized_keys`. Chosen.
- **A separate `ansible` user with passwordless sudo**: Proxmox has no sudo by default, and passwordless sudo is as powerful as root while needing a manual bootstrap on every node. Rejected.
- **Keep the manual runbook**: no code to maintain, but no proof that a node matches the others.

## Decision

The role `proxmox_host` manages the Proxmox hosts' package repositories, NIC offload settings and QDevice client; creating and joining the cluster stay manual.

## Consequences

- A new node gets the same setup in one run, and drift shows in `--check --diff`.
- The role was written against the hand-configured hosts and proven with `changed=0`, then a drift test in check mode.
- The Ansible key is root on every node: it has a passphrase, and one line revokes it.

## Sources

- [#69](https://github.com/Karppimc/homelab-platform/issues/69), the plan comment on it, and [#76](https://github.com/Karppimc/homelab-platform/pull/76)
