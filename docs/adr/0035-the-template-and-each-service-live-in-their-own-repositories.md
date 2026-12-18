# 0035. The template and each service live in their own repositories

- Status: Accepted
- Date: 2026-11-15

## Context

The platform should look to a team the way it would in a company: the team owns its service and its CI, the platform owns the baseline, the chart and the policies.

## Options considered

- **A GitHub template repository** (`Karppimc/service-template`) and **one repository per service** with its own CI; this repository holds only what the platform owns plus two small files per workload. Chosen.
- **Services inside this repository**: simpler for one person, but mixes ownership and gives every team write access to the platform.

Other options were not recorded when the decision was made.

## Decision

Services are created from `Karppimc/service-template` into their own repositories; this repository registers them with a workload file and an Application.

## Consequences

- Clear ownership and separate CI per service; `Karppimc/reference-service` is the running example.
- More repositories to keep in step; an onboarding guide ({i(135)}) ties them together.

## Sources

- [#17](https://github.com/Karppimc/homelab-platform/issues/17), [#32](https://github.com/Karppimc/homelab-platform/pull/32)
