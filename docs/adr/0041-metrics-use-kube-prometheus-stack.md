# 0041. Metrics use kube-prometheus-stack

- Status: Accepted
- Date: 2026-10-25

## Context

Every service should get metrics, dashboards and alerts by default. At the time the cluster had memory to spare, before later components took it.

## Options considered

- **kube-prometheus-stack**: the de facto standard for Kubernetes metrics, with the Prometheus operator, Grafana, ready-made dashboards and alert rules. Chosen.
- Lighter alternatives were considered but are not named in the record of the decision.

Other options were not recorded when the decision was made.

## Decision

Metrics, dashboards and alerting come from kube-prometheus-stack, version pinned in its Argo CD Application.

## Consequences

- Default dashboards and rules from day one; platform rules add to them (`platform/alerts/`).
- It is the largest memory user on the workers, and Prometheus's local volume pins it to one node: when that node went down (December 2026), alerting went with it. An external dead man's switch now notices that ([ADR 0054](0054-healthchecks-io-notices-when-alerting-stops.md)).

## Sources

- [`feat(observability): add kube-prometheus-stack with Grafana`](https://github.com/Karppimc/homelab-platform/commit/59ca3c0) (2026-10-25)
