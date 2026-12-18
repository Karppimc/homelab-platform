# 0043. Logs carry few, stable labels

- Status: Accepted
- Date: 2026-10-25

## Context

Loki indexes labels, not log content. Every label value combination is a stream; high-cardinality labels (request IDs, user IDs, pod hashes) blow up the index.

## Options considered

- **Only namespace, pod, container, node and app as labels**, set by Alloy; everything high-cardinality stays in the log line and is searched with filters. Chosen.
- **Rich labels from the log content**: faster filtering for those fields, at the cost of a large index.

Other options were not recorded when the decision was made.

## Decision

Alloy attaches five stable labels; nothing else becomes a label.

## Consequences

- A small index and predictable memory for Loki.
- Queries on other fields scan log lines, which is fine at this volume.

## Sources

- [`feat(observability): add Loki and Alloy for logs`](https://github.com/Karppimc/homelab-platform/commit/fd70d7c) (2026-10-25)
