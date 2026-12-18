# 0007. k3s is the Kubernetes distribution

- Status: Accepted
- Date: 2026-10-21

## Context

The cluster runs on three VMs with 4 GB of memory each, on hosts with 16 GB. Memory spent on the control plane is memory the platform's own workloads (observability, policy, GitOps) cannot use.

## Options considered

- **k3s**: CNCF-conformant Kubernetes in one binary, with a light datastore and default components (Traefik, ServiceLB, local-path, metrics-server). Chosen.
- **kubeadm**: upstream Kubernetes, more components to run and operate, more control-plane memory.

Other options were not recorded when the decision was made.

## Decision

The cluster runs k3s, version pinned in the Ansible vars, with its default components enabled.

## Consequences

- More memory left for observability and platform workloads.
- The datastore is SQLite on the single control plane (docs/recovery.md); there is no HA control plane.
- Some defaults (Flannel, ServiceLB) are lighter than what larger platforms use; replacing them is planned work (Cilium, MetalLB).

## Sources

- README, "Design decisions", added in [`docs: update README for phase 2`](https://github.com/Karppimc/homelab-platform/commit/f466496) (2026-10-21)
