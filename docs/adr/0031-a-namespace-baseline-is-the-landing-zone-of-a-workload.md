# 0031. A namespace baseline is the landing zone of a workload

- Status: Accepted
- Date: 2026-11-15

## Context

Teams should get an environment without manual work from the platform team, and every environment should come with the same guardrails: quotas, default limits, isolation and a scoped Argo CD project.

## Options considered

- **A local Helm chart driven by one small workload file** (name, owner, quota size, source repositories); an ApplicationSet deploys it per file: Namespace, ResourceQuota, LimitRange, default-deny NetworkPolicies and an AppProject limited to that namespace. A Helm chart rather than Kustomize, because the name and quota size are parameters, not patches. Chosen.
- **Kustomize overlays per workload**: every workload a set of patches.

Other options were not recorded when the decision was made.

## Decision

A workload's landing zone is `platform/workloads/<name>.yaml`, rendered by the `namespace-baseline` chart; removing the file never deletes the namespace.

## Consequences

- A new environment is one reviewed file; the guardrails are the same everywhere.
- The baseline denies egress except DNS: a workload that calls out adds its own NetworkPolicy.
- `preserveResourcesOnDeletion` and `Prune=false` on the Namespace keep data safe when a file is removed by mistake; deleting a namespace is a deliberate manual step.

## Sources

- [#12](https://github.com/Karppimc/homelab-platform/issues/12), [#26](https://github.com/Karppimc/homelab-platform/pull/26)
