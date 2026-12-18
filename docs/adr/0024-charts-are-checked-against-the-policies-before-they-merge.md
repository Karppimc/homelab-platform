# 0024. Charts are checked against the policies before they merge

- Status: Accepted
- Date: 2026-11-15

## Context

Kyverno background scans never see Helm hook Jobs, and a hook rejected at admission blocks the whole Argo CD sync. A chart upgrade that breaks a policy would only show up in the cluster, possibly as a stuck sync of Argo CD itself.

## Options considered

- **Render every chart in CI** with the version and values from its Argo CD Application, and apply the policies to the workloads, Helm hooks included (`scripts/check-chart-policies.py`). Plain manifest directories were added later. Chosen.
- **Rely on admission in the cluster**: catches the problem after the merge.

Other options were not recorded when the decision was made.

## Decision

Every chart and manifest directory that Argo CD deploys is checked against the Kyverno policies in the pull request.

## Consequences

- A chart upgrade that breaks a policy fails the pull request, not the cluster.
- The check depends on public Helm repositories being reachable from CI.
- Pods that an operator creates from a custom resource (Prometheus, Alertmanager) are not rendered, so only background scans see them.

## Sources

- [#4](https://github.com/Karppimc/homelab-platform/issues/4), [#23](https://github.com/Karppimc/homelab-platform/pull/23)
- Plain manifest directories added in [#66](https://github.com/Karppimc/homelab-platform/issues/66)
