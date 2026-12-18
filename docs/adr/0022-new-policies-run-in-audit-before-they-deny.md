# 0022. New policies run in Audit before they deny

- Status: Accepted
- Date: 2026-10-28

## Context

Kyverno policies were added to a cluster that already ran third-party charts. A policy that denies from day one would have blocked workloads that were already running, or an Argo CD sync, without warning.

## Options considered

- **Audit first**: run each policy in Audit/Warn, fix every finding or give it an exception, then switch to Deny. Helm hook Jobs, which background scans never see, are checked separately. Chosen.
- **Deny from the start**: faster, but breaks running syncs.

Other options were not recorded when the decision was made.

## Decision

Every new policy starts in Audit; it switches to Deny only when nothing in the cluster violates it.

## Consequences

- Enforcement broke nothing when the policies were switched to Deny.
- A policy is weaker until it denies; the audit period is part of the plan.
- `scripts/check-chart-policies.py` prints audit-only violations as warnings, so the remaining findings stay visible.

## Sources

- [`docs: mark phase 5 (policy as code) complete`](https://github.com/Karppimc/homelab-platform/commit/2e317bd) (2026-10-28)
