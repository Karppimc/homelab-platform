# 0018. Internal names use home.arpa

- Status: Accepted
- Date: 2026-10-19

## Context

Platform services need names (Argo CD, Grafana), and the names must not collide with public domains or be taken by someone else later.

## Options considered

- **`.home.arpa`**: reserved for home networks by RFC 8375, so it never resolves publicly. Chosen.

Other options were not recorded when the decision was made.

## Decision

Internal names end in `.home.arpa`; the local CA is name-constrained to it.

## Consequences

- No collisions with real domains, and a certificate from the local CA is useless for any public name.
- Public trust is impossible: browsers trust the names only after the local CA is imported, and name resolution needs a hosts file until LAN DNS exists.

## Sources

- README, "Design decisions", added in [`README added`](https://github.com/Karppimc/homelab-platform/commit/df6462f) (2026-10-19)
- [RFC 8375](https://www.rfc-editor.org/rfc/rfc8375)
