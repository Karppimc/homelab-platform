# 0037. The baseline sets no CPU limits

- Status: Accepted
- Date: 2026-11-15

## Context

Kubernetes can cap a container's CPU (a limit) and memory. A CPU limit throttles a container even when cores next to it are idle; a memory limit protects the node from an out-of-memory crash.

## Options considered

- **No CPU limits**: the ResourceQuota counts CPU requests but not limits, and the LimitRange sets no default CPU limit. Memory requests and limits are required by policy. Chosen.
- **Default CPU limits per container**: predictable, but wastes idle CPU and throttles bursts.

Other options were not recorded when the decision was made.

## Decision

Workloads get memory limits but no CPU limits; CPU is shared by requests.

## Consequences

- Idle cores are used, and no service is throttled for no reason.
- A noisy neighbour can use spare CPU; requests still guarantee each workload its share.

## Sources

- [#12](https://github.com/Karppimc/homelab-platform/issues/12), [#26](https://github.com/Karppimc/homelab-platform/pull/26)
