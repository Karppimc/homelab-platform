# 0040. Secrets are created in the cluster, never committed

- Status: Accepted
- Date: 2026-10-25

## Context

The repository is public, and some components need credentials (the Grafana admin, later the Discord webhook and API tokens). Plain Kubernetes Secrets cannot go into Git.

## Options considered

- **Ansible creates them in the cluster** (`bootstrap-secrets.yml`): random values once, and values from Ansible Vault on every run. Chosen until a secret manager exists.
- **Sealed Secrets or SOPS**: secrets in Git, encrypted; more moving parts at the time.

Other options were not recorded when the decision was made.

## Decision

Secrets are created by `bootstrap-secrets.yml` from random values or Ansible Vault; charts use `existingSecret`.

## Consequences

- Nothing secret is in Git; the vault file is encrypted.
- The cluster depends on the playbook after a rebuild (run it before Argo CD), and the vault password is a single point of failure (kept in the password manager).
- Planned replacement: External Secrets and OpenBao ({i(115)}).

## Sources

- [`feat(observability): add kube-prometheus-stack with Grafana`](https://github.com/Karppimc/homelab-platform/commit/59ca3c0) (2026-10-25)
