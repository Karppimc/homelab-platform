# Recovery

What the platform needs to come back after a loss, where each piece is kept, and how it is restored. The three runbooks at the end cover the losses that matter most. Tested restores are marked with their date; everything else is a written procedure that has not been run.

## Recovery matrix

| State | Lives in | Backup | Restore |
|---|---|---|---|
| k3s VMs: OS, k3s, `local-path` volumes (Prometheus on worker-2, Loki on worker-1) | VM disks on `local-lvm` of `pve` / `pve2` | PBS `pbs-main`, nightly 02:30, keep 7 daily, 4 weekly, 6 monthly | `qmrestore`, see runbook A. Worker tested 2026-12-05 |
| k3s datastore: every Kubernetes object, Secrets included | SQLite `state.db` + WAL in `/var/lib/rancher/k3s/server/db` on `k3s-cp-1` | Inside the nightly backup of VM 201, taken with guest-agent fs-freeze | Restore VM 201. **Tested 2026-12-06**: 30 GB in 65 s, `PRAGMA integrity_check` ok, k3s started with the cluster's nodes from the backup |
| Template 9000 | `local-lvm` on `pve` | PBS, Sundays 03:30 | `qmrestore` to 9000 on `pve`; it comes back as a template |
| Platform configuration (Applications, values, policies, alerts, workload files) | Git, `main` on GitHub | GitHub | Argo CD syncs it; on a new cluster `ansible-playbook playbooks/argocd.yml` |
| Ansible Vault contents (k3s token, Discord webhook, heartbeat URL, exporter tokens) | `ansible/inventory/group_vars/k3s_cluster/vault.yml`, encrypted, in Git | GitHub | Needs the vault password |
| In-cluster Secrets created outside Git (`grafana-admin`, `alertmanager-discord`, `alertmanager-heartbeat`, `pve-exporter`, `pbs-exporter`, `homelab-ca`) | k3s datastore | The datastore backup, and the sources below | `ansible-playbook playbooks/bootstrap-secrets.yml`: writes the vault-backed ones and the CA again; `grafana-admin` gets a new password only if it is missing |
| Ansible Vault password | `~/.ansible-vault-pass` on the workstation | Keeper | Copy back, mode 0600. **Without it the vault is lost for good** |
| Local CA key and certificate | `~/.homelab-ca/ca.key`, `ca.crt` on the workstation | Keeper | Copy back, mode 0600 for the key. A lost key means a new CA, trusted again on every device |
| Terraform state | `infra/terraform/proxmox/terraform.tfstate` on the workstation | Keeper attachment, **uploaded again by hand after every `terraform apply`** | Copy back. Without it: `terraform import` for each VM, the ISO and the PBS VM |
| Terraform's Proxmox API token | `infra/terraform/proxmox/terraform.tfvars` | None needed | `pveum user token add terraform@pve <name>` with the same privilege separation as the old token (`pveum user token list terraform@pve`), then remove the old one (CLAUDE.md, Secrets) |
| SSH keys `id_ed25519` (VMs) and `id_ed25519_proxmox` (Ansible, root on the nodes) | `~/.ssh` on the workstation | Keeper, with their passphrases | Copy back, mode 0600, add to keychain |
| kubeconfig | `~/.kube/homelab.yaml` | None needed | Copy `/etc/rancher/k3s/k3s.yaml` from `k3s-cp-1` and set `server:` to `https://192.168.1.230:6443` |
| Proxmox cluster configuration in `/etc/pve` (storage, backup jobs, notifications, users, tokens, ACLs, corosync) | Replicated by pmxcfs on both nodes | The other node; not in PBS | A surviving node keeps it; a node that joins again receives it |
| Proxmox host configuration outside `/etc/pve` (repositories, NIC fix, QDevice client, metrics exporters) | Each node | The Ansible role `proxmox_host` | `ansible-playbook playbooks/proxmox.yml` |
| PBS VM 300 and its configuration (datastore, user, token, jobs, notifications) | `pve2`, OS disk on `local-lvm` | **None** | Reinstall PBS, attach the existing data disk, recreate the configuration from CLAUDE.md ("Backups"). Not tested |
| The backups themselves | Datastore `main` on the USB disk in `pve2` | **None, on site only** | Known gap (CLAUDE.md). Replacing the disk: CLAUDE.md, "Replacing the backup disk"; the backups up to 2026-12-08 stay on the old Toshiba disk |
| Root passwords (`pve`, `pve2`, PBS), PBS token secret, the Discord webhooks | The systems | Keeper | Re-enter; webhooks can also be recreated in Discord |
| Healthchecks.io check `homelab-alerting` (notices when alerting stops) | Healthchecks.io | None needed | Create it again (period 10 min, grace 10 min, mail), put the new ping URL in the vault, run `bootstrap-secrets.yml` |
| QDevice on the Raspberry Pi | `corosync-qnetd` on the Pi | None needed | Reinstall the package and run `pvecm qdevice setup` (CLAUDE.md, the Pi rule) |
| Metrics and logs history | Prometheus and Loki volumes inside the worker VMs | Only inside the VM backups; 7-day retention | Restore the worker VM; history older than 7 days before the newest data is deleted on start |

## Runbook A: the control plane VM is lost or broken

The cluster keeps running workloads without the control plane, but nothing can be deployed or rescheduled.

1. Pick the backup: `pvesm list pbs-main | grep '/201/'`. The datastore comes back as it was at that time: anything created in the cluster later and not in Git is gone.
2. If VM 201 still exists, stop it and remove it: `qm stop 201 && qm destroy 201 --purge`. Never run a restored copy next to the original: they share the IP address and the k3s identity.
3. Restore to the **same VM ID** on the node Terraform names for it (`k3s_nodes`, `node_name`): `qmrestore pbs-main:backup/vm/201/<time> 201 --storage local-lvm`, then `qm start 201`. Keep the VM's name `k3s-cp-1`: cloud-init sets the hostname from it, and a different name registers a new node next to the old one.
4. Wait for `kubectl get nodes`: the workers reconnect on their own. Argo CD syncs whatever changed in Git since the backup.
5. Run `ansible-playbook playbooks/bootstrap-secrets.yml` if a vault-backed secret was rotated after the backup.
6. `terraform plan`: the restored VM has the configuration of the backup (for example `cpu: host` from before #67). Apply, then roll the pending change out with `qm reboot 201` (CLAUDE.md, k3s cluster).

A test of this restore, without touching the original, goes to a new VM ID with the network unplugged (`link_down=1`; CLAUDE.md, Backups). k3s refuses to start without a default route, so inside the test VM add one that leads nowhere:

```bash
qm guest exec <id> -- bash -c "ip link add dummy0 type dummy && ip addr add 192.168.1.230/24 dev dummy0 && ip link set dummy0 up && ip route add default via 192.168.1.1 dev dummy0 onlink"
qm guest exec <id> -- python3 -c "import sqlite3; print(sqlite3.connect('file:/var/lib/rancher/k3s/server/db/state.db?mode=ro', uri=True).execute('PRAGMA integrity_check').fetchone())"
qm guest exec <id> -- k3s kubectl get nodes
```

## Runbook B: a Proxmox node is lost

The cluster keeps quorum with the other node and the QDevice. The lost node's VMs are down.

1. Decide whether the node comes back. If it is only down (power, repair), wait: its VMs start again with it (`onboot`).
2. If it is gone, restore its VMs from PBS on the surviving node, the control plane first (runbook A, steps 3–4), with `qmrestore ... <same id> --storage local-lvm`. Watch the RAM: one node has 16 GB, and all four VMs need 16 GB. Run the control plane and one worker, and leave the third VM until there is room.
3. If `pve` is lost, restore template 9000 from PBS as well. If `pve2` is lost, the PBS VM and the USB HDD are gone with it: attach the HDD to `pve`, add `pve` to the nodes of storage `usb-backup`, install a new PBS VM there and attach the existing logical volume as its data disk (not tested).
4. Remove the dead node from the cluster only when it will never return: `pvecm delnode <name>` on the survivor.
5. Terraform: set `node_name` of every restored VM to the surviving node (and `pbs.node_name` if PBS moved), take the dead node out of `proxmox_nodes`, and check `terraform plan` before any apply.
6. A replacement node joins as described in CLAUDE.md ("Adding a Proxmox node").

## Runbook C: the workstation is lost

Nothing in the cluster depends on the workstation, but every change does.

1. Set up WSL (Debian) and the tools as listed in CLAUDE.md ("Workstation setup"), and clone the repository to `~/homelab-platform`.
2. From Keeper:
   - the vault password to `~/.ansible-vault-pass`
   - the CA key and certificate to `~/.homelab-ca/`
   - both SSH keys to `~/.ssh/`
   - the Terraform state to `infra/terraform/proxmox/terraform.tfstate`

   Set the private files to mode 0600, and add the keys to keychain in `~/.bashrc`.
3. Create a new Terraform API token with `pveum` and write it to `terraform.tfvars`, then delete the old token.
4. Fetch the kubeconfig (see the matrix) to `~/.kube/homelab.yaml`.
5. Check that everything answers:
   - `ansible all -m ansible.builtin.ping`
   - `kubectl get nodes`
   - `terraform plan`, which must show no changes. A plan that wants to create VMs means the state is out of date

## Runbook D: the backup disk dropped off the USB bus

Seen on 2026-12-19 (#155): the USB hub between `pve2` and the backup disk dropped for a few seconds, and the disk came back under a new device name (`sdc` became `sdb`). The PBS VM's data disk, the LV `usb-backup/vm-300-disk-0`, kept pointing at the old device, so every read inside PBS failed. Nothing alerted then; since #159 `ProxmoxBackupMissing` fires when PBS has not listed a k3s VM's backups for 30 minutes, and since #91 `DiskMissing` when the disk is gone or has a new device name. The signs:

- `vzdump` fails with `Input/output error (os error 5)` on `.../owner` or `index.json.blob`
- PBS hides the groups it cannot read: they disappear from `pvesm list pbs-main` and from the PBS UI, although the backups are still on the disk
- `journalctl -k` on `pve2` shows `USB disconnect` and `Synchronize Cache(10) failed: DID_ERROR`

Check, on `pve2`:

```bash
dmsetup table usb--backup-vm--300--disk--0     # linear <major>:<minor> 2048
readlink -f /dev/disk/by-id/ata-WDC_WD10S21X-24R1BT0-SSHD-8GB_WD-WX51AA4AXJ1L
ls -l <that device>                            # the same major, minor as the table?
```

If the numbers differ, the mapping points at a device that is gone. Fix, on `pve2`:

1. `qm shutdown 300` (the PBS VM; `qm stop 300` if it hangs)
2. `lvchange -an usb-backup/vm-300-disk-0`, then `lvchange -ay usb-backup/vm-300-disk-0`
3. Check that `dmsetup table` now names the current device and that a read works: `dd if=/dev/mapper/usb--backup-vm--300--disk--0 of=/dev/null bs=1M count=64 iflag=direct`
4. `qm start 300`, wait a minute, then `pvesm list pbs-main` on any node: every group is back
5. Run the missed backups (`vzdump <ids> --storage pbs-main --mode snapshot`) and look at the kernel log for the cause

A reboot of `pve2` maps the disk again too. The disk was on a powered USB hub until 2026-12-29; it is now connected straight to the node with a USB adapter, which removes the hub as a cause.
