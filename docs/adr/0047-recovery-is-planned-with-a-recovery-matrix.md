# 0047. Recovery is planned with a recovery matrix

- Status: Accepted
- Date: 2026-12-06

## Context

The original plan was scheduled k3s datastore snapshots through Ansible. Meanwhile PBS started backing up the control plane VM, datastore included. The state that really had no backup lived outside the cluster: the vault password, the CA key and the Terraform state on one workstation.

## Options considered

- **A recovery matrix** (`docs/recovery.md`) listing every piece of state with its backup and restore, plus runbooks, with the control plane restore tested before it counted. Chosen.
- **Ansible datastore snapshots** as first planned: would only duplicate what PBS already captures. Dropped.

## Decision

Recovery is documented as a matrix and three runbooks; workstation-only secrets have copies in the password manager.

## Consequences

- The gaps that mattered were found and closed (vault password, CA key, Terraform state).
- The Terraform state copy is manual and only current after each apply; a remote backend remains a known gap.

## Sources

- [#15](https://github.com/Karppimc/homelab-platform/issues/15) (re-scoped), [#77](https://github.com/Karppimc/homelab-platform/pull/77)
