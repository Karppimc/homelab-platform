# 0048. The backup client cannot delete backups

- Status: Accepted
- Date: 2026-12-05

## Context

Proxmox VE reaches PBS with an API token. Whatever that token may do, a compromised node may do too. Pruning old backups runs on the PBS server anyway.

## Options considered

- **`DatastoreBackup` only** on `/datastore/main`: the token can back up and restore its own backups, never prune or delete. Chosen.
- **`DatastorePowerUser`**, as first planned: adds pruning from the client, which the server already does.

## Decision

The Proxmox storage `pbs-main` uses the token `pve@pbs!cluster` with `DatastoreBackup` only; pruning runs on PBS.

## Consequences

- A compromised node can add backups but cannot remove the old ones.
- Proxmox's own retention must stay "keep all", or its prune attempts would fail.

## Sources

- [#62](https://github.com/Karppimc/homelab-platform/issues/62), [#64](https://github.com/Karppimc/homelab-platform/pull/64)
