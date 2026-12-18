# 0023. Policies are tested like code

- Status: Accepted
- Date: 2026-11-13

## Context

The policies decide what the cluster admits. A mistake in one, such as a condition that never matches or an exception that is too wide, gives no error: bad pods are simply admitted.

## Options considered

- **Kyverno CLI tests in CI**: good, bad and edge-case resources for every policy under `tests/policies/`, run with `kyverno test` using the cluster's Kyverno version. Excluded resources are asserted with `result: skip`. Chosen.
- **Rely on the cluster's own admission and background reports**: finds problems only after a merge.

Other options were not recorded when the decision was made.

## Decision

Every policy has tests under `tests/policies/`, and every policy change comes with test cases; CI runs them on every pull request.

## Consequences

- A change that lets a bad pod through, or widens an exception, fails the pull request.
- The CLI version must stay equal to the cluster's Kyverno (pinned in one place).
- The tests live outside `platform/`, so Argo CD never applies the test pods.

## Sources

- [#2](https://github.com/Karppimc/homelab-platform/issues/2), [#5](https://github.com/Karppimc/homelab-platform/pull/5) (the `validate` workflow with Kyverno tests)
