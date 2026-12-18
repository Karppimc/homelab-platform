# 0002. Ansible installs k3s and bootstraps the cluster

- Status: Accepted
- Date: 2026-10-19

## Context

Once Terraform has created the VMs, something has to install k3s on them, join the workers, taint the control plane, fetch the kubeconfig and, later, bootstrap Argo CD. The steps must be idempotent, so the same run can be repeated on existing nodes. As with the provisioning tool (ADR 0001), the project is a portfolio, so the tool should be one that jobs ask for.

## Options considered

- **Ansible**: agentless over SSH, idempotent modules, already the natural tool for configuring the operating system of the nodes, and named in many platform and infrastructure job postings. Chosen.
- **k3sup**: a small tool that installs k3s over SSH with one command per node. It was considered; it covers the install itself but not the rest of the node configuration, and Ansible was chosen because the job market asks for it.
- Other ways (cloud-init alone, shell scripts) were not weighed in detail.

## Decision

Ansible installs k3s and bootstraps the cluster: `playbooks/k3s.yml` installs the pinned k3s version and configures the nodes, `playbooks/bootstrap-secrets.yml` creates the Secrets that must not be in Git, and `playbooks/argocd.yml` installs Argo CD once, after which Argo CD manages itself.

## Consequences

- Terraform and Ansible each do what they are best at: lifecycle and state for the VMs, idempotent configuration inside them.
- The same tool later took on the Proxmox hosts themselves (`playbooks/proxmox.yml`).
- Playbooks must stay idempotent (`creates:`, modules instead of shell), which the review skill and `ansible-lint` check.
- Revisit if the cluster is ever provisioned by a tool that installs Kubernetes itself (for example a cloud-managed cluster).

## Sources

- [`3 node 3ks cluster`](https://github.com/Karppimc/homelab-platform/commit/2651885) and [`Phase 2 done`](https://github.com/Karppimc/homelab-platform/commit/4ef30b1) (2026-10-19), the first playbooks
- README, "Design decisions": "Terraform for VMs, Ansible for node configuration" and "Argo CD bootstrapped by Ansible"
- [#18](https://github.com/Karppimc/homelab-platform/issues/18): the owner's answer on 2026-12-18: other tools were considered, Ansible was chosen because the job market wants it
