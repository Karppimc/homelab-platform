# 0044. Ingress certificates come from a local CA

- Status: Accepted
- Date: 2026-11-16

## Context

Platform UIs (Argo CD, Grafana) and services should use HTTPS. The internal names end in `home.arpa`, which is not a public domain.

## Options considered

- **A local CA kept outside the cluster and outside Git** (`~/.homelab-ca/`), name-constrained to `home.arpa`; cert-manager signs every Ingress certificate with it. It survives a rebuild and is trusted once per device. Chosen.
- **Self-signed certificates per service**: every certificate trusted separately, and a new one after every rebuild.
- **Let's Encrypt**: not possible, because `home.arpa` is not a public domain.

## Decision

cert-manager's ClusterIssuer `homelab-ca` signs Ingress certificates with the local CA.

## Consequences

- One trust step per device; a leaked CA key could only sign `home.arpa` names.
- The CA has to be imported by hand on each device (Firefox separately), and nothing alerts yet on a certificate that fails to renew (planned in #91).
- The CA key is backed up in the password manager (docs/recovery.md).

## Sources

- [#33](https://github.com/Karppimc/homelab-platform/issues/33), [#50](https://github.com/Karppimc/homelab-platform/pull/50)
