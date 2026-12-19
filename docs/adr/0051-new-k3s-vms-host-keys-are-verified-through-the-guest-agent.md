# 0051. New k3s VMs' host keys are verified through the guest agent

- Status: Accepted
- Date: 2026-12-19

## Context

`make down` and `make up` re-create the k3s VMs, and every new VM generates new SSH host keys on first boot. Ansible checks host keys (`host_key_checking = True` in `ansible.cfg`), so the first rebuild on 2026-12-19 stopped at `REMOTE HOST IDENTIFICATION HAS CHANGED` (#154). The Proxmox nodes' keys had been checked by hand: the fingerprint from the node's web shell against `ssh-keyscan`, before they went into `known_hosts`. The VMs have the QEMU guest agent from the template, and Ansible already has root SSH to the Proxmox nodes.

## Options considered

These were weighed when the fix for #154 was written:

- **Turn host key checking off** for the k3s VMs (`host_key_checking = False` or `StrictHostKeyChecking=no`). Simplest, but Ansible would then send the k3s token and the vault-backed Secrets to whatever answers on the IP. Not chosen.
- **Trust on first use**: remove the old entry and accept whatever key the VM presents first (`ssh-keyscan` into `known_hosts`, or `StrictHostKeyChecking=accept-new`). One line, but it checks nothing at exactly the moment the key is new. Not chosen.
- **Read the key inside the VM through the guest agent** (`qm guest exec <id> -- cat /etc/ssh/ssh_host_ed25519_key.pub` on the VM's Proxmox node) and add it only when it matches the key the VM presents on the LAN. The same check that was done by hand for the Proxmox nodes, over a channel that does not go through the network the key protects. Chosen.

## Decision

`make up` runs `scripts/trust-k3s-host-keys.sh` between Terraform and the playbooks: for each k3s VM it compares the ed25519 key read through the guest agent with the key `ssh-keyscan` sees, replaces the VM's `known_hosts` entry only on a match, and stops on a mismatch.

## Consequences

- A rebuild needs no manual host key step, and Ansible keeps strict host key checking
- A mismatch stops `make up` before any secret is sent; a VM whose entry already matches is left alone, so re-runs change nothing
- The script depends on root SSH to the Proxmox nodes (the Ansible key `~/.ssh/id_ed25519_proxmox`, loaded by keychain) and on the guest agent in template 9000; without either it times out after 10 minutes
- Only the ed25519 key is pinned. Revisit if the VMs get host certificates (an SSH CA would replace per-VM keys) or if VMs are created somewhere without a guest agent

## Sources

- Issue [#154](https://github.com/Karppimc/homelab-platform/issues/154) and pull request [#156](https://github.com/Karppimc/homelab-platform/pull/156)
- `scripts/trust-k3s-host-keys.sh`
- CLAUDE.md, "Adding a Proxmox node" step 3: how the Proxmox nodes' host keys were verified
