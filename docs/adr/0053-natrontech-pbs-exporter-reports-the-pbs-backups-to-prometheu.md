# 0053. natrontech/pbs-exporter reports the PBS backups to Prometheus

- Status: Accepted
- Date: 2026-12-29

## Context

On 2026-12-19 the backup disk dropped off the USB bus, and Proxmox Backup Server hid two backup groups for hours without an alert ([#155](https://github.com/Karppimc/homelab-platform/issues/155)). prometheus-pve-exporter knows whether a VM is in a backup job, not when its last backup was taken or whether PBS can still read it. That information is only in the PBS API. The exporter must run with a read-only token and pass the Kyverno policies.

## Options considered

- **natrontech/pbs-exporter** (chosen): reports the time of the last finished backup per backup group and leaves out unfinished or damaged ones, so a hung backup cannot look fresh. It has regular releases and a small image that runs as a non-root user. It always reads the server status too, which needs `Sys.Audit`.
- **katbyte/pbs-exporter**: more metrics, such as the result of the last backup task, but the repository was four days old and had no releases.
- **bodhispace-xyz/pbs-exporter-rs**: comparable metrics, but hardly any users (one star), and its documentation asks for `Sys.Audit` as well.

## Decision

`natrontech/pbs-exporter`, pinned by version and digest, runs in the namespace `monitoring` as plain manifests, like prometheus-pve-exporter. Its token has `DatastoreAudit` on `/datastore/main` and `Audit` on `/system/status`, and it verifies the PBS certificate.

## Consequences

- Prometheus knows the age of every VM's newest backup, so a missing or old one can raise an alert.
- The token can read the server's status as well as the datastore, which is more than the issue asked for. Without it the exporter reports `pbs_up 0` all the time, and a dead PBS would look the same as a missing permission. The token cannot read backup contents, change or delete anything.
- The PBS certificate is in the repository (it is public). A reinstalled PBS has a new certificate, and the exporter fails until the ConfigMap is updated.
- The exporter runs in the k3s cluster whose VMs it watches: when the cluster is down, nothing reports missing backups.
- Its documentation names PBS 3.x as tested, and the platform runs 4.2. Revisit the choice if a PBS upgrade breaks it or the project stops releasing.

## Sources

- [#159](https://github.com/Karppimc/homelab-platform/issues/159) and its [plan](https://github.com/Karppimc/homelab-platform/issues/159#issuecomment-8199966123)
- [natrontech/pbs-exporter v0.11.0](https://github.com/natrontech/pbs-exporter/tree/v0.11.0), [katbyte/pbs-exporter](https://github.com/katbyte/pbs-exporter), [bodhispace-xyz/pbs-exporter-rs](https://github.com/bodhispace-xyz/pbs-exporter-rs)
- The permission on the server status: [`src/api2/node/status.rs`](https://github.com/proxmox/proxmox-backup/blob/master/src/api2/node/status.rs) in Proxmox Backup Server
