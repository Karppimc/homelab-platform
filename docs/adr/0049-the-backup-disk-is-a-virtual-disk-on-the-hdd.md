# 0049. The backup disk is a virtual disk on the HDD

- Status: Accepted
- Date: 2026-12-05

## Context

The PBS VM needs the backup HDD as its datastore, and the VM is managed by Terraform. Passing a host disk path to a VM requires root, and the Terraform token is not root.

## Options considered

- **LVM storage `usb-backup` on the HDD, with one large virtual disk** for the PBS VM, created by Terraform. Chosen: the whole VM stays in code.
- **Passing the whole disk through** (`/dev/disk/by-id/...`): needs root and `ignore_changes` on every disk of the VM. Rejected.

## Decision

The PBS data disk is `scsi1` on the LVM storage `usb-backup`, sized in `pbs.data_disk`.

## Consequences

- The VM is fully in Terraform.
- Replacing the HDD means recreating the LVM storage and the data disk (CLAUDE.md, "Replacing the backup disk"; done once already).

## Sources

- [#62](https://github.com/Karppimc/homelab-platform/issues/62), the plan comment on it, [#63](https://github.com/Karppimc/homelab-platform/pull/63)
