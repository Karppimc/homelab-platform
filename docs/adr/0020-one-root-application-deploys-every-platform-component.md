# 0020. One root Application deploys every platform component

- Status: Accepted
- Date: 2026-10-24

## Context

The platform consists of many components (Argo CD, Kyverno, the monitoring stack, cert-manager, policies, alerts, workloads), each deployed by Argo CD. Adding one should not need a manual `kubectl apply` or a click in the UI.

## Options considered

- **App-of-apps**: a single root Application (`platform/bootstrap/root.yaml`) watches `platform/apps/`, where each file is one component's Application. Chosen.
- **One Application created by hand per component**: every addition is a manual step outside Git.

Other options were not recorded when the decision was made.

## Decision

A root Application deploys everything in `platform/apps/`; adding a component is a commit with one Application file.

## Consequences

- Adding or removing a component is a reviewed Git change.
- Workloads come from an ApplicationSet (`platform/apps/workloads.yaml`) instead, one Application per workload file.
- A broken root Application stops new components from deploying; the argocd playbook re-applies it.

## Sources

- [`feat(gitops): add app-of-apps root and Argo CD self-management`](https://github.com/Karppimc/homelab-platform/commit/a69a515) (2026-10-24)
