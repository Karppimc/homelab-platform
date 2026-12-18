# 0027. Workloads must carry the standard labels

- Status: Accepted
- Date: 2026-11-15

## Context

Dashboards, alerts and cost views need to know what a workload is and who owns it. Third-party charts often label the controller but not its pods.

## Options considered

- **A policy that requires `app.kubernetes.io/name`, `part-of` and `managed-by`** on Deployments, StatefulSets, DaemonSets, Jobs, CronJobs, their pod templates and Pods, in Audit first, then Deny. Jobs are matched themselves, because a Job whose pods are rejected is created fine and then never completes. Chosen.
- **Labels as a convention only**: no enforcement, labels drift.

Other options were not recorded when the decision was made.

## Decision

`require-standard-labels` denies workloads without the three labels, outside `kube-system` and `kyverno`.

## Consequences

- Every workload can be grouped by name, part and manager.
- Charts that do not label their pods need chart values or a narrow exception before they can be deployed; an ad hoc pod needs `--labels`.

## Sources

- [#13](https://github.com/Karppimc/homelab-platform/issues/13), [#25](https://github.com/Karppimc/homelab-platform/pull/25) (Audit)
- Switched to Deny in [#27](https://github.com/Karppimc/homelab-platform/pull/27)
