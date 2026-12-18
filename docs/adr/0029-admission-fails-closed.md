# 0029. Admission fails closed

- Status: Accepted
- Date: 2026-10-28

## Context

If Kyverno is down, its admission webhook cannot answer. Kubernetes then either rejects matching requests (fail closed) or admits them unchecked (fail open).

## Options considered

- **`failurePolicy: Fail`**, with `kube-system` and `kyverno` excluded so the cluster and Kyverno itself can always recover. Chosen.
- **`failurePolicy: Ignore`**: nothing is blocked while Kyverno is down, but anything can slip through.

Other options were not recorded when the decision was made.

## Decision

The denying policies use `failurePolicy: Fail`; `kube-system` and `kyverno` are excluded.

## Consequences

- No workload is admitted unchecked.
- While Kyverno is down, matching resources cannot be created; seen briefly while its admission pod moved during node drains.

## Sources

- [`docs: mark phase 5 (policy as code) complete`](https://github.com/Karppimc/homelab-platform/commit/2e317bd) (2026-10-28)
