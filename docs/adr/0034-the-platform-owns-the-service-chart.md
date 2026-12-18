# 0034. The platform owns the service chart

- Status: Accepted
- Date: 2026-11-15

## Context

Every service needs a Deployment, Service and ServiceMonitor that pass the policies: labels, security context, probes, memory limits, metrics. If each service carries its own copy of these templates, a policy change means changing every service.

## Options considered

- **A platform-owned Helm chart** (`platform/service-chart`); a service supplies only `deploy/values.yaml` from its own repository. CI proves the chart passes every policy without an exception. Chosen.
- **A template copied into every service**: the service owns everything, and drifts.

Other options were not recorded when the decision was made.

## Decision

Services are deployed with the platform's service chart and their own values file; a policy change is fixed in the chart.

## Consequences

- One change in the chart reaches every service.
- Today services read the chart from `main`, so a chart change reaches every service at the same moment; versioning the chart as an OCI artefact is planned ({i(136)}).

## Sources

- [#30](https://github.com/Karppimc/homelab-platform/issues/30), [#31](https://github.com/Karppimc/homelab-platform/pull/31)
