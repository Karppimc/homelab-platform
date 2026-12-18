# 0039. Prometheus discovers ServiceMonitors in every namespace

- Status: Accepted
- Date: 2026-10-25

## Context

Services should get monitoring without asking the platform team to change the monitoring stack.

## Options considered

- **Cluster-wide discovery**: Prometheus selects ServiceMonitors, PodMonitors and rules in any namespace (`*SelectorNilUsesHelmValues: false`). A service opts in by shipping a ServiceMonitor, which the service chart does. Chosen.
- **Only monitors labelled for the release**: more control, but every team needs the right label or a change to the stack.

Other options were not recorded when the decision was made.

## Decision

Prometheus picks up ServiceMonitors from every namespace.

## Consequences

- Monitoring is self-service.
- Any namespace can add scrape targets and rules; the policies and the baseline are the guardrails, not the monitoring stack.

## Sources

- [`feat(observability): add kube-prometheus-stack with Grafana`](https://github.com/Karppimc/homelab-platform/commit/59ca3c0) (2026-10-25)
