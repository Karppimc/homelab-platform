# 0021. Argo CD runs as a lean install

- Status: Accepted
- Date: 2026-10-24

## Context

Argo CD's chart defaults include Dex, notifications and components sized for larger clusters. The cluster has 4 GB workers on 16 GB hosts, and Argo CD shares them with the monitoring stack and Kyverno.

## Options considered

- **A lean install**: Dex and notifications off, one replica per component, a memory limit on every container. Chosen.
- **The chart defaults or an HA install**: more resilience, more memory, and at the time the cluster ran on one physical host, where HA brought nothing.

Other options were not recorded when the decision was made.

## Decision

Argo CD runs with Dex and notifications disabled, single replicas and memory limits on every component.

## Consequences

- Less memory used; every component passes the memory policy.
- The limits were sized for an empty cluster and have been raised twice (controller 1Gi, repo-server 512Mi); they are re-checked when components are added.
- The cluster now spans two Proxmox hosts (ADR 0011), so the "single host" argument against HA no longer holds; revisit if Argo CD downtime starts to matter.

## Sources

- [`feat(gitops): bootstrap Argo CD with Ansible and Helm`](https://github.com/Karppimc/homelab-platform/commit/c28d016) (2026-10-24)
- CLAUDE.md, "Known gaps" (the raised limits)
