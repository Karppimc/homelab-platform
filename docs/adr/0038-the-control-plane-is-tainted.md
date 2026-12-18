# 0038. The control plane is tainted

- Status: Accepted
- Date: 2026-10-28

## Context

k3s schedules workloads on its server node by default. The control plane has 4 GB, and the API server alone uses about 2.3 GiB once the Kyverno CRDs are installed: a heavy workload there could take cluster management down.

## Options considered

- **Taint the control plane `CriticalAddonsOnly=true:NoExecute`** so only k3s system components and node agents run there; heavy workloads also keep a control-plane anti node affinity as a second guard. Chosen.
- **Let workloads run on the control plane**: more capacity, at the risk of the API server.

Other options were not recorded when the decision was made.

## Decision

The k3s control plane is tainted by the k3s playbook; DaemonSets that must run everywhere (node-exporter, Alloy) carry a matching toleration.

## Consequences

- Cluster management keeps its memory.
- Only two nodes run workloads, and a DaemonSet that forgets the toleration silently skips the control plane.

## Sources

- [`feat(ansible): taint the k3s control plane`](https://github.com/Karppimc/homelab-platform/commit/4e3f233) (2026-10-28)
