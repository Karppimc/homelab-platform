# 0001. Terraform provisions the Proxmox VMs

- Status: Accepted
- Date: 2026-10-19

## Context

The platform runs on Proxmox VE, and its VMs (the k3s nodes, later the Proxmox Backup Server VM) have to be created, changed and rebuilt from code, so a rebuild gives the same machines and every change is reviewed in a pull request. The project is also a portfolio for platform and cloud engineering roles, so the tool should be one that those jobs ask for.

## Options considered

- **Terraform** with the `bpg/proxmox` provider: declarative, plans before it applies, keeps state, and is the infrastructure-as-code tool that job postings for platform and cloud roles name most often. Chosen.
- **OpenTofu**: the open-source fork of Terraform with the same language and providers. It was considered; Terraform was chosen because it is the one the job market asks for.
- Other tools were considered in passing; none was weighed in detail, and their reasons are not recorded.

## Decision

Terraform provisions the Proxmox VMs. One root configuration (`infra/terraform/proxmox`) calls reusable modules (`infra/terraform/modules`), and every change goes through `terraform plan` in a pull request before an apply.

## Consequences

- The VMs are reproducible and reviewable; `terraform plan` shows a change before it touches the cluster.
- Terraform keeps state, which is local to one workstation today (a known gap in CLAUDE.md; a copy is kept in the password manager after every apply).
- Terraform is under the Business Source License. If that ever matters for this project, OpenTofu is the fallback: the same configuration and provider work with it, so a switch is small.
- Revisit when the state moves to a remote backend, or when OpenTofu becomes the more requested tool.

## Sources

- [`feat(infra): proxmox provider and test VM`](https://github.com/Karppimc/homelab-platform/commit/1d47315) (2026-10-19), the first Terraform configuration
- README, "Design decisions": "Proxmox instead of bare-metal k3s" and "Terraform for VMs, Ansible for node configuration"
- [#18](https://github.com/Karppimc/homelab-platform/issues/18): the owner's answer on 2026-12-18: other tools were considered, Terraform and Ansible were chosen because the job market wants them
