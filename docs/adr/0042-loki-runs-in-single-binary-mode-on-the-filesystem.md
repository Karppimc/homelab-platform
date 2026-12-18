# 0042. Loki runs in single-binary mode on the filesystem

- Status: Accepted
- Date: 2026-10-25

## Context

Logs from every pod should be searchable next to the metrics. Loki has several deployment modes; the log volume of this platform is small.

## Options considered

- **Single binary on the filesystem**: one pod, no object storage and no memcached caches. Chosen.
- **The scalable modes** (simple scalable, microservices) with object storage: built for volumes far beyond this platform, at a memory cost larger than the whole log volume justifies.

Other options were not recorded when the decision was made.

## Decision

Loki runs as one pod with filesystem storage and 7-day retention.

## Consequences

- Low memory and few moving parts.
- The filesystem volume is pinned to one node; losing that node loses the logs, and a cluster off for more than 7 days loses its history at start.
- Object storage (MinIO, planned) would allow the scalable mode later.

## Sources

- [`feat(observability): add Loki and Alloy for logs`](https://github.com/Karppimc/homelab-platform/commit/fd70d7c) (2026-10-25)
