# 0005. VMs boot from cloud images configured by cloud-init

- Status: Accepted
- Date: 2026-10-19

## Context

Terraform creates the nodes, so a new VM must come up configured without anyone at its console: user, SSH key, static IP and DNS.

## Options considered

- **A cloud image template** (Ubuntu 24.04, template 9000) cloned per VM and configured at first boot by cloud-init. Chosen.
- **Installing each VM from an ISO**: needs manual installer steps or a separate automation for them.

Other options were not recorded when the decision was made.

## Decision

Every VM is a clone of the cloud-image template 9000; cloud-init sets its user, SSH key and network at first boot.

## Consequences

- No manual installation steps; a node is ready for Ansible a minute after `terraform apply`.
- The template is built by hand once; it is backed up weekly to PBS (docs/recovery.md) and has to be rebuilt to change the base image.
- cloud-init sets the hostname from the VM name, which matters when a VM is restored under another name (docs/recovery.md, runbook A).

## Sources

- README, "Design decisions", added in [`README added`](https://github.com/Karppimc/homelab-platform/commit/df6462f) (2026-10-19)
