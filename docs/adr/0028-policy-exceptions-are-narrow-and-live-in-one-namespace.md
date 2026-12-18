# 0028. Policy exceptions are narrow and live in one namespace

- Status: Accepted
- Date: 2026-10-28

## Context

Some third-party workloads cannot meet a policy: Alloy must run as root to read node log files, and the podinfo chart cannot set the standard labels. Exceptions are a way around the policies, so they must not become a general escape hatch.

## Options considered

- **PolicyExceptions per policy and per workload**, honoured only in the `kyverno` namespace, so a team cannot exempt its own workload. Chosen.
- **Exclude whole namespaces from a policy**: simpler, but exempts everything in them.

Other options were not recorded when the decision was made.

## Decision

Exceptions target one policy and one workload and live in `platform/policies/` with namespace `kyverno`, the only namespace Kyverno honours them from.

## Consequences

- Every exception is visible in one place and reviewed like code; the tests assert them with `result: skip`.
- Removing a workload means removing its exception too.

## Sources

- [`docs: mark phase 5 (policy as code) complete`](https://github.com/Karppimc/homelab-platform/commit/2e317bd) (2026-10-28)
