# 0033. Services are published over HTTPS only

- Status: Accepted
- Date: 2026-11-17

## Context

The service chart can publish a service through an Ingress. A service on the paved road should not end up on plain HTTP by mistake.

## Options considered

- **The chart attaches every Ingress to Traefik's `websecure` entry point and always requests a certificate** from cert-manager with the local CA. Chosen.

Other options were not recorded when the decision was made.

## Decision

An Ingress from the service chart is HTTPS-only, with a certificate for its `*.home.arpa` host.

## Consequences

- A service cannot be published unencrypted through the paved road.
- Only `*.home.arpa` names work, because the local CA is name-constrained; a public name needs another issuer.

## Sources

- [#52](https://github.com/Karppimc/homelab-platform/pull/52)
