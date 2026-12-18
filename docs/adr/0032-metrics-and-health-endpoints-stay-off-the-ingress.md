# 0032. Metrics and health endpoints stay off the Ingress

- Status: Accepted
- Date: 2026-11-17

## Context

A service published through an Ingress exposes every path it serves, including `/metrics` and the health endpoints, which are meant for Prometheus and the kubelet only. A plain Ingress cannot exclude paths.

## Options considered

- **A second Ingress for exactly those paths**, with a higher router priority and a Traefik Middleware that answers 403. Chosen: it fixes every service in one chart without changing the service contract.
- **A separate admin port in every service**: cleaner, but changes every service and its template.

## Decision

The service chart blocks the metrics and health paths at the Ingress with a 403; Prometheus and the probes reach them inside the cluster.

## Consequences

- Every service on the chart is covered at once.
- The solution depends on Traefik (its Middleware and router priority); replacing the ingress controller means redoing it.

## Sources

- [#54](https://github.com/Karppimc/homelab-platform/pull/54)
