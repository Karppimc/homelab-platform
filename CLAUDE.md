# CLAUDE.md – homelab-platform

Context for Claude Code and for anyone joining the project. Read this before making changes.

## What this project is

A portfolio **Internal Developer Platform** built on repurposed hardware, demonstrating platform engineering: infrastructure as code, configuration management, GitOps, policy as code, observability by default and developer self-service. The README describes the public-facing story; this file describes how to work in the repo.

## Environment

| Item | Value |
|---|---|
| Hypervisor | Proxmox VE 9.3, two-node cluster `homelab` with a QDevice (table below) |
| Terraform endpoint | `https://192.168.1.50:8006` (`pve`); every node answers the cluster API |
| LAN | `192.168.1.0/24`, gateway/DNS `192.168.1.1` (ASUS RT-AC66U B1) |
| DHCP pool | `.2`–`.229`. **`.230`–`.254` is reserved for static server IPs**. `pve` (.50) and the Pi (.196) are inside the pool and have DHCP reservations in the router |
| VM template | ID `9000` on `pve`, Ubuntu 24.04 cloud image, qemu-guest-agent baked in, empty machine-id |
| Storage | VM disks and cloud-init on `local-lvm`, local to each node (nothing is shared) |

### Proxmox cluster

| Member | Hardware | Address | Role |
|---|---|---|---|
| `pve` (node ID 1) | Lenovo Y50-70: i7-4720HQ, 16 GB RAM, 1 TB SATA SSD, ext4 + LVM-thin | `pve.home.arpa`, 192.168.1.50 | `k3s-cp-1`, `k3s-worker-1`; holds template 9000 |
| `pve2` (node ID 2) | Lenovo ThinkCentre M920q: i5-9400T (6 cores), 16 GB RAM in one of two slots, 512 GB SATA SSD, ext4 + LVM-thin | `pve2.home.arpa`, 192.168.1.240 | `k3s-worker-2`, `pbs`; the backup HDD (USB) |
| QDevice | Raspberry Pi `kubepi` (Debian 13), the production web server | 192.168.1.196 (eth0), TCP 5403 | `corosync-qnetd`: the third vote, nothing else |

- One corosync link (link0) over the LAN. Expected votes 3, quorum 2: any one member can be down. QDevice algorithm `ffsplit`, tie-breaker lowest node ID: if the two nodes lose each other but both still reach the Pi, `pve` (the node with the VMs) keeps quorum
- Without quorum `/etc/pve` is read-only: running VMs keep running, but nothing can be started or changed, and `onboot` VMs do not start after a reboot. With two members down, `pvecm expected 1` on the survivor restores quorum until the others return
- Upgrade both nodes together (one at a time) so they run the same Proxmox version
- `pve2`'s Intel I219-LM (e1000e) has TSO/GSO/GRO off (`post-up /sbin/ethtool -K nic0 tso off gso off gro off` on `nic0` in `/etc/network/interfaces`) against the driver's "Detected Hardware Unit Hang", which would drop the node out of the cluster
- Changing a member's IP after it has joined means editing `corosync.conf` and certificates by hand: pick the address before joining. If a join fails with `hostname verification failed`, the target's web certificate lacks its IP: `pvecm updatecerts --force` there
- **The hosts never sleep.** On 2026-12-15 a sleep keypress (`systemd-logind: Suspend key pressed short`) suspended `pve2` for three days: `k3s-worker-2`, Prometheus and the PBS VM were down, and nothing alerted because Prometheus went down with the node (#140). The role `proxmox_host` masks `sleep`, `suspend`, `hibernate` and `hybrid-sleep` and installs `/etc/systemd/logind.conf.d/proxmox-host.conf` (suspend and hibernate keys and the lid switch ignored; it replaced a hand-made `lid.conf` on the laptop `pve`). `systemctl suspend` is refused and logind reports `CanSuspend=no`; the power key still shuts a host down cleanly
- After a node comes back from an outage, its API (`pveproxy`, `pvedaemon`) can keep reporting the cluster as not quorate although `pvecm status` says Quorate (seen 2026-12-18 after the suspend: `ProxmoxClusterNotQuorate` kept firing for 20 minutes). `systemctl reload pvedaemon pveproxy` on that node refreshes it without downtime
- **Host metrics.** The role `proxmox_host` runs `prometheus-node-exporter` (Debian package, port 9100) and `smartctl-exporter` (release binary pinned by version and SHA256 in the role's defaults, unpacked in `/opt`, port 9633) on both nodes. They listen on the LAN address and systemd (`IPAddressAllow`) lets in only the k3s nodes and the host itself: from the workstation a request times out, test with `ssh root@<node> curl http://<node ip>:9100/metrics`. Prometheus scrapes them through the ScrapeConfigs in `platform/proxmox-hosts/`, `instance` is the node's name. The hosts share `job="node-exporter"` with the k3s nodes, so the chart's node alerts cover them; the CPU totals in Grafana count them too. SMART covers all three disks, the USB backup disk included (the bridge passes it through). smartctl-exporter looks for disks every 10 minutes, and one that drops off the bus disappears from its metrics. Disk temperatures also come from the kernel module `drivetemp`, for the SATA disks only
- Proxmox alerts (`platform/alerts/proxmox.yaml`): `ProxmoxClusterNotQuorate` and `ProxmoxNodeDown` (critical), `ProxmoxQDeviceDown`, `ProxmoxGuestNotRunning` (onboot=1 but stopped for 10 minutes, so an offline migration longer than that fires it), `ProxmoxK3sVMNotBackedUp` (VMs tagged `k3s` outside every backup job), `ProxmoxBackupDatastoreFilling` (storage `pbs-main` over 80 % for an hour) and `ProxmoxExporterDown`
- Disk alerts (`platform/alerts/disks.yaml`, from smartctl-exporter): `DiskSmartFailed` and `DiskMissing` (critical; missing means gone under its device name, so a USB disk that comes back as another `sdX` fires too, and a planned swap fires for up to a day), `DiskSectorErrorsIncreasing` (growth within a day, because the healthy SanDisk SSD in `pve2` always reports 100 reallocated sectors), `DiskTemperatureHigh` (over 55 °C for 30 minutes) and `DiskMetricsMissing` (neither host answers; one host is covered by `TargetDown`)
- Backup alerts (`platform/alerts/backup.yaml`, from pbs-exporter): `ProxmoxBackupMissing` (critical: PBS lists no finished backup of a VM tagged `k3s`, because none was taken or its group cannot be read), `ProxmoxBackupStale` (the newest one is over 26 hours old; expected after the cluster has been off that long, until a backup has run) and `ProxmoxBackupServerDown` (PBS or the exporter has not answered for 15 minutes, so the other two are blind)

### Adding a Proxmox node

1. Check the CPU first: it must support `x86-64-v3` (Intel Haswell or AMD Zen 1 and newer): `for f in avx avx2 bmi1 bmi2 fma movbe f16c abm xsave; do grep -qw $f /proc/cpuinfo && echo "$f ok" || echo "$f MISSING"; done`. An older CPU would force every k3s VM down to `x86-64-v2-AES`
2. Install Proxmox VE (same major and minor version as the cluster), ext4 + LVM-thin, a static IP from `.230`–`.254`, hostname `pveN.home.arpa`. Pick the address for good: changing it after the join is manual work
3. Verify its SSH host key (`ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` in its web shell) against `ssh-keyscan -t ed25519 <ip> | ssh-keygen -lf -`, then add it to `~/.ssh/known_hosts`
4. Join from the new node: `pvecm add 192.168.1.50 --link0 <new ip>`. The cluster's `/etc/pve` arrives with it: storage (`pbs-main`), backup jobs (node "All"), notifications, and the Ansible key in `authorized_keys`
5. Add the node to `proxmox` in `ansible/inventory/hosts.yml` (and `host_vars/<node>.yml` for NIC workarounds; check its driver with `readlink /sys/class/net/nic0/device/driver`), then `ansible-playbook playbooks/proxmox.yml --check --diff` and the real run. This upgrades nothing: run `apt dist-upgrade` so it matches the other nodes
6. QDevice: with an **odd** number of nodes, remove it (`pvecm qdevice remove`; Proxmox recommends a QDevice only for even node counts) and set `proxmox_host_qdevice_client: false` in `group_vars/proxmox`; the Pi's `corosync-qnetd` can then be stopped. With an even number again, set it up as described under the Pi rule below
7. Monitoring: add an endpoint for the node to `platform/pve-exporter/servicemonitor.yaml` and its IP to the egress of `platform/pve-exporter/networkpolicy.yaml`, and a target for it to both ScrapeConfigs in `platform/proxmox-hosts/`. The role has installed the exporters in step 5. A new **k3s** node needs a run of `playbooks/proxmox.yml`, or the exporters refuse the scrapes that come from it
8. Terraform: add the name to `proxmox_nodes`; a VM moves there by changing its `node_name` (a live migration)
9. Update the tables in this file and the README's hardware table

### Backups (Proxmox Backup Server)

| Item | Value |
|---|---|
| Server | VM 300 `pbs` on `pve2`, `pbs.home.arpa`, `https://192.168.1.233:8007` (port 8007, user `root`, realm Linux PAM; password in the password manager). PBS 4.2, no-subscription repository. VM and ISO in `infra/terraform/proxmox/pbs.tf`; the OS was installed by hand |
| Disk | WD WD10S21X 1 TB SSHD (serial WD-WX51AA4AXJ1L) over USB 3 on `pve2` (straight to the node through a USB-SATA adapter since 2026-12-29: the powered hub before it dropped the disk on 2026-12-19, recovery in `docs/recovery.md` runbook D), since 2026-12-14 (the Toshiba 3 TB before it was loud; the backups up to 2026-12-08 stay on it). LVM storage `usb-backup` (only on `pve2`) holds one 900 GB virtual disk, the PBS VM's `scsi1` (excluded from Proxmox backups) |
| Datastore | `main`, ext4, `/mnt/datastore/main` inside the PBS VM |
| Proxmox storage | `pbs-main` (all nodes, content `backup`, keep all: pruning is PBS's job), fingerprint pinned |
| Credentials | PBS user `pve@pbs` (no password) with token `pve@pbs!cluster`; both have only `DatastoreBackup` on `/datastore/main`: back up and restore their own backups, never prune or delete. The token secret lives only in `/etc/pve/priv/storage/pbs-main.pw` and the password manager |
| Jobs | Proxmox backup job `k3s VMs to PBS`: VMs 201, 211, 212, daily 02:30, snapshot mode, `repeat-missed` (a job missed while the cluster was off runs at the next start). Job `cloud-init template to PBS`: template 9000, Sundays 03:30, `repeat-missed` (the template never changes, so weekly is enough and dedup makes each run nearly free). Only the PBS VM (300) is in no job, on purpose. PBS: prune job `prune-main` 04:00 (keep 7 daily, 4 weekly, 6 monthly), garbage collection 05:00, verify job `verify-main` Saturdays 06:00 (skip verified, re-verify after 30 days) |

- What is backed up where, and how to restore after losing the control plane, a node or the workstation: `docs/recovery.md` (control plane restore tested 2026-12-06)
- A backup is incremental and deduplicated: the first run of the three VMs stored about 6.7 GiB of chunks for 20 GiB of data
- **Restore** (tested 2026-12-05 with worker-2's backup, 50 GB in 71 s, and on 2026-12-29 from the new disk with the control plane's backup, 30 GB in 96 s: booted, guest agent answering, k3s datastore present). A restored k3s VM is a copy of the live node (IP, k3s identity), so it must not reach the LAN while the original runs:
  ```bash
  # on the node that should run the copy
  pvesm list pbs-main                                    # pick the backup
  qmrestore pbs-main:backup/vm/<id>/<time> <new-id> --storage local-lvm --unique 1
  qm set <new-id> --name restore-test --onboot 0 --net0 virtio,bridge=vmbr0,link_down=1
  qm start <new-id>; qm agent <new-id> ping              # boot waits ~2 min for the missing network
  qm stop <new-id> && qm destroy <new-id> --purge        # after the check
  ```
  To replace a lost VM instead, restore to its own ID with the network on, after the original is gone. Single files can be taken from a backup in the Proxmox UI (storage `pbs-main` → Backups → File Restore; not tested)
- **Replacing the backup disk** (done 2026-12-14). The backups on the old disk stay there; the new disk starts empty:
  1. On `pve2`: `qm shutdown 300`; if the old disk is already gone, `dmsetup remove usb--backup-vm--300--disk--0`
  2. Find the new disk by serial (`ls -l /dev/disk/by-id/ | grep -v part`), wipe it (`pvesh set /nodes/pve2/disks/wipedisk --disk /dev/sdX`), then `pvcreate` and `vgcreate usb-backup` on its `/dev/disk/by-id/...` path: the storage `usb-backup` becomes active again
  3. Remove the old data disk from VM 300: `qm set 300 --delete scsi1`; a leftover `unusedN` line that points at the missing volume is deleted from `/etc/pve/nodes/pve2/qemu-server/300.conf` by hand (`qm disk unlink` fails on a missing volume)
  4. Set `pbs.data_disk` to fit the disk and `terraform apply`: it adds `scsi1` in place. bpg 0.117 may fail after creating the disk ("Defined disk interface not supported"); a second plan and apply only starts the VM
  5. In PBS: `proxmox-backup-manager datastore remove main`, `systemctl disable mnt-datastore-main.mount`, delete the unit file, `systemctl daemon-reload`, then `proxmox-backup-manager disk fs create main --disk sdb --filesystem ext4 --add-datastore true`
  6. Removing the datastore drops its jobs and ACLs: `datastore update main --gc-schedule 05:00 --notification-mode notification-system`, `prune-job create prune-main ...`, `verify-job create verify-main ...` and the two `acl update /datastore/main DatastoreBackup` (values in the table above)
  7. Run a backup of every VM and a verify
- VM 300 has `prevent_destroy`: destroying it would delete the data disk with every backup. The PBS VM itself is not backed up; after losing it, reinstall PBS on a new OS disk, attach the existing data disk and add its directory as datastore `main` again (not tested)
- Rotate the token: `proxmox-backup-manager user delete-token pve@pbs cluster`, then `generate-token` and the two `acl update` commands again, and paste the new secret into Datacenter → Storage → `pbs-main` → Edit
- **Notifications to Discord.** Proxmox VE (Datacenter → Notifications) and PBS (Configuration → Notifications) each have a webhook target `discord` and a matcher `discord-problems`: severity `warning` or `error`, or type `system-mail` (mail to root from local daemons, e.g. smartd disk warnings). Successful runs (`info`) are not sent. Mail is off: the hosts have no mail relay, so every notification mailed to root bounced, and the bounce came back to Discord as system mail. The `default-matcher` (mail to root) is disabled on Proxmox VE and on PBS since 2026-12-14, and Discord is the only channel. The message is severity, title and host only (`{"content": "**{{ severity }}** · {{ escape title }}\nHost: {{ fields.hostname }}"}`): a backup job's full `{{ message }}` exceeds Discord's 2000-character limit, Discord rejects it and the notification is lost. Details are in the task log. PBS datastore `main` has `notification-mode notification-system` set explicitly, otherwise its jobs could bypass the matchers. Tested 2026-12-05: Test button on both, a failing `vzdump 999 --storage pbs-main` on `pve`, and `sendmail root` on PBS. Delivery errors show in `journalctl -u pve-notify-worker` (PVE), not in the job's task log

### k3s cluster

| Node | Proxmox node | VM ID | IP | vCPU | RAM | Disk |
|---|---|---|---|---|---|---|
| k3s-cp-1 (control plane) | `pve` | 201 | 192.168.1.230 | 2 | 4 GB | 30 GB |
| k3s-worker-1 | `pve` | 211 | 192.168.1.231 | 3 | 4 GB | 50 GB |
| k3s-worker-2 | `pve2` | 212 | 192.168.1.232 | 3 | 4 GB | 50 GB |

- k3s version pinned to `v1.36.5+k3s1` in Ansible vars
- Default k3s components are enabled (Traefik, ServiceLB, local-path, metrics-server)
- The control plane is tainted `CriticalAddonsOnly=true:NoExecute` (set by the k3s playbook: `config.yaml` for fresh installs, `k8s_taint` for existing nodes). Only k3s system components tolerate it. **DaemonSets that must run on every node (node-exporter, Alloy) need a `CriticalAddonsOnly` toleration**; a toleration limited to `effect: NoSchedule` is not enough. Heavy workloads also keep a control-plane anti node affinity as a second guard. The control plane API server alone uses ~2.3 GiB after the Kyverno CRDs
- SSH user on all VMs: `santeri` (key-based only)
- RAM budget per Proxmox node: ~14 GB for VMs + ~2 GB for the host; `pve` runs 8 GB of VMs, `pve2` 8 GB (`k3s-worker-2` and `pbs`). Check memory before adding workloads or nodes.
- A VM's Proxmox node is `node_name` in `k3s_nodes` (Terraform). Changing it migrates the VM with its disk (`migrate = true`, never a re-create), live: the k3s VMs use the CPU model `x86-64-v3` (`vm_cpu_type`), which both hosts support. Tested 2026-12-06 with `qm migrate 212 <node> --online --with-local-disks` both ways: 4–12 minutes for the 50 GB disk, 37 ms downtime, no reboot, the k3s node stayed Ready. A move outside Terraform must end where `node_name` says, or the next plan migrates it back. The PBS VM uses `x86-64-v2-AES` and can move too, but its data disk sits on `pve2`'s USB HDD
- An apply never reboots a k3s VM (`reboot_after_update = false` in the module): a change that needs a restart, such as the CPU type, waits as a pending Proxmox change. Roll it out one node at a time, the control plane last: `kubectl drain <node> --ignore-daemonsets --delete-emptydir-data`, Reboot from Proxmox (`qm reboot <id>`; a reboot inside the guest does not apply pending changes), wait for Ready, `kubectl uncordon <node>`

The production website (karppimc.com) runs on a separate Raspberry Pi and is **out of scope**. Never touch it from this repo: no Ansible, Terraform or other automation against it. Its one platform role, the QDevice, was installed by hand (the Debian package `corosync-qnetd`). `pvecm qdevice setup` needs root SSH from the node that runs it, so for a re-setup: add that node's `/root/.ssh/id_rsa.pub` to the Pi's `/root/.ssh/authorized_keys` prefixed with `from="<node IP>"`, run the command, delete the key, and check that `ssh -o BatchMode=yes root@192.168.1.196 true` is denied. Never enable root password login on the Pi.

## Repository layout

```
infra/terraform/proxmox/   Terraform: VMs on Proxmox (bpg/proxmox provider); calls the k3s-node module per node;
                           pbs.tf = the Proxmox Backup Server VM and its installer ISO
infra/terraform/modules/   Reusable Terraform modules, each with its own README (k3s-node = one VM)
ansible/                   Ansible: k3s installation, Argo CD bootstrap
  ansible.cfg
  inventory/hosts.yml
  inventory/group_vars/k3s_cluster/vars.yml
  inventory/group_vars/k3s_cluster/vault.yml   (Ansible Vault, encrypted)
  requirements.yml         collections (kubernetes.core, community.crypto) from GitHub, pinned by commit
  playbooks/k3s.yml
  playbooks/bootstrap-secrets.yml  (localhost; creates in-cluster Secrets: random ones once, e.g. grafana-admin, and
                           vault-backed ones on every run, e.g. alertmanager-discord)
  playbooks/argocd.yml     (runs on localhost via kubeconfig; Helm install only on a fresh cluster)
  playbooks/proxmox.yml    the Proxmox hosts (group proxmox, as root): package repositories, NIC offload fix,
                           QDevice client, no sleep, metrics exporters; role roles/proxmox_host, per-host settings in inventory/host_vars/
platform/                  GitOps: everything here is deployed by Argo CD from GitHub main
  bootstrap/root.yaml      root Application, applied by the argocd playbook
  apps/                    one Application per component (argocd.yaml = self-management)
  argocd/values.yaml       Argo CD Helm values
  demo/values.yaml         podinfo demo app values (namespace demo)
  kyverno/values.yaml      Kyverno Helm values (namespace kyverno)
  cert-manager/values.yaml cert-manager Helm values (namespace cert-manager)
  cert-manager-issuers/    ClusterIssuer `homelab-ca` (local CA); Application `cert-manager-issuers`. An Ingress gets a
                           certificate with the annotation cert-manager.io/cluster-issuer: homelab-ca and a tls secretName
  alerts/                  PrometheusRules beyond the kube-prometheus-stack defaults (Argo CD applications, Kyverno
                           denials, the Proxmox cluster, the VM backups, disks, certificates), namespace monitoring; Application `alerts`
  policies/                Kyverno ValidatingPolicy (policies.kyverno.io/v1, CEL); ClusterPolicy is deprecated in 1.19, do not use it
                           PolicyExceptions live here too but must use namespace kyverno (only namespace honoured)
  monitoring/              kube-prometheus-stack, Loki and Alloy values (namespace monitoring)
  dashboards/              the platform's Grafana dashboards, one JSON file each; kustomization.yaml makes the ConfigMaps that
                           Grafana's sidecar loads into the folder Platform; Application `dashboards`, namespace monitoring
  pve-exporter/            prometheus-pve-exporter as plain manifests (Deployment, Service, ServiceMonitor that scrapes
                           both Proxmox nodes, NetworkPolicy); Application `pve-exporter`, namespace monitoring
  proxmox-hosts/           ScrapeConfigs for node-exporter and smartctl-exporter on the Proxmox hosts (installed by
                           the role proxmox_host); Application `proxmox-hosts`, namespace monitoring
  pbs-exporter/            natrontech/pbs-exporter as plain manifests, plus the PBS certificate it verifies (ConfigMap);
                           Application `pbs-exporter`, namespace monitoring
  namespace-baseline/      local Helm chart, the landing zone of one workload: Namespace, ResourceQuota, LimitRange,
                           NetworkPolicies (default deny) and an AppProject. values.schema.json validates workload files
  service-chart/           local Helm chart for services: Deployment, Service, ServiceMonitor (and an HTTPS-only Ingress
                           when ingress.host is set; metrics and health paths answer 403 through a Traefik Middleware)
                           from a values file that lives in the service's repo
                           (deploy/values.yaml). Must pass every policy without an exception
  apps/reference.yaml      the reference service: chart platform/service-chart from this repo, values from
                           Karppimc/reference-service (deploy/values.yaml); a release is an image.tag change in that repo
  workloads/               one values file per workload (name, owner, quota, sourceRepos); the ApplicationSet
                           platform/apps/workloads.yaml creates an Application baseline-<name> from each
tests/alertmanager/        notification data (<case>.json) and the expected Discord title and message for each
tests/alerts/              promtool unit tests for the rules in platform/alerts/ (<name>_test.yaml per manifest)
tests/service-chart/       example values for the service chart (what a service's deploy/values.yaml looks like)
tests/policies/            Kyverno CLI tests, one directory per policy (kyverno-test.yaml + resources.yaml).
                           Kept outside platform/ on purpose: Argo CD would apply the test pods
.github/workflows/         validate.yml: CI checks on every PR and on main (required check: validate)
scripts/                   check-chart-policies.py: renders the charts in platform/apps and applies the Kyverno policies (CI and workstation);
                           also checks the workloads in plain manifest directories that an Application deploys from this repo
                           check-namespace-baseline.sh: lints the baseline chart and validates its render per workload file
                           check-alert-rules.py: extracts the rule groups from platform/alerts/ and runs promtool
                           check rules and test rules with tests/alerts/; fails if an alert has no test
                           check-alertmanager.py: amtool check-config of the Alertmanager config, the route of each kind of alert and the Discord
                           templates rendered for tests/alertmanager/ (compared with the expected files)
                           check-dashboards.py: the dashboards in platform/dashboards/: listed in the kustomization, unique uid and
                           title, known data source UIDs, valid PromQL (promtool)
                           trust-k3s-host-keys.sh: after Terraform re-creates the k3s VMs, verifies their host keys
                           through the Proxmox guest agent and updates known_hosts (run by make up)
                           kubeconform.sh: kubeconform with the pinned schema locations; used by make lint-manifests
                           and by the namespace baseline and service chart checks
                           check-service-chart.sh: renders the service chart with tests/service-chart/values.yaml, then
                           kubeconform, schema negatives and the Kyverno policies
Makefile                   make up / down / lint and one target per CI check; reads the pinned versions from validate.yml
mkdocs.yml                 documentation site (Material for MkDocs, GitHub Pages via .github/workflows/pages.yml);
                           its pages are docs/*.md, its nav is in mkdocs.yml
docs/adr/                  architecture decision records, one file per decision; README.md is the index (adr.sh keeps it in step)
docs/modules/              one report per course module (NN-<name>.md): what was built, how to test it, what was
                           learned; linked from the README skills table and the site's Portfolio section
docs/recovery.md           recovery matrix (what is backed up where) and runbooks: control plane lost, Proxmox node
                           lost, workstation lost
.yamllint                  yamllint config for the whole repo
README.md                  Public project description and roadmap
CLAUDE.md                  This file
```

Note: `group_vars` must live next to the inventory (or the playbook), otherwise Ansible silently ignores it.

Argo CD reads `platform/` from GitHub `main`, not from the workstation: **changes take effect only after the PR is merged to `main`**. The Argo CD chart version lives in `platform/apps/argocd.yaml`; the version in the playbook is only for bootstrapping a fresh cluster. The repo is public, so never commit plain Kubernetes Secrets (use Sealed Secrets or SOPS when needed).

## Workstation setup

All work happens in **WSL (Debian)** in `~/homelab-platform`, not on the Windows filesystem. The tools, their versions, access and the first-PR path are on the site's [New engineer](docs/new-engineer.md) page; `install-ci-tools.sh` from the golden-path plugin installs the CI tool versions from `validate.yml`. `KUBECONFIG=~/.kube/homelab.yaml` must be set (exported in `~/.bashrc`), otherwise kubectl uses `~/.kube/config`. SSH keys are loaded with `keychain`.

## Common commands

The `Makefile` wraps the lifecycle and every check: `make help` lists the targets, `make lint` runs what CI runs (CI calls the same targets), `make up` plans and applies Terraform (asks), trusts the new VMs' SSH host keys (`scripts/trust-k3s-host-keys.sh`: read inside each VM through the guest agent, added only when they match what the VM presents) and runs the playbooks in order, `make down` destroys the k3s VMs only (PBS keeps `prevent_destroy`, the Pi is never touched; the VMs stay in their backup job, `purge_on_destroy = false`). The commands below are what the targets run.

```bash
# Proxmox cluster (as root on a node; the Pi command with sudo on the Pi)
pvecm status              # expect Quorate: Yes, Total votes: 3, Flags: Quorate Qdevice
corosync-qnetd-tool -l    # on the Pi: both nodes listed, votes ACK

# Infrastructure
cd infra/terraform/proxmox
terraform plan            # always read the plan before applying
terraform apply

# Cluster
cd ansible
ansible all -m ping
ansible-playbook playbooks/k3s.yml
ansible-playbook playbooks/bootstrap-secrets.yml
ansible-playbook playbooks/argocd.yml
ansible-playbook playbooks/proxmox.yml --check --diff   # Proxmox hosts; expect changed=0, then run without --check

# The UIs have certificates from the local CA; trust ~/.homelab-ca/ca.crt once per device (README, "TLS").
# Argo CD UI: https://argocd.home.arpa (Windows hosts file → 192.168.1.230),
# user admin, password in password manager. TLS ends at Traefik (server.insecure).
# Fallback if the Ingress is broken:
kubectl -n argocd port-forward svc/argocd-server 8080:80   # http://localhost:8080

# Grafana UI: https://grafana.home.arpa (hosts file), user admin, password:
kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d

# Verify
kubectl get nodes -o wide
kubectl get pods -A

# Checks that CI runs (workflow validate); run them before opening a PR
terraform -chdir=infra/terraform fmt -check -recursive   # root and modules
terraform -chdir=infra/terraform/proxmox validate
yamllint .
(cd ansible && ansible-lint)
scripts/check-namespace-baseline.sh   # helm lint + render + kubeconform for every file in platform/workloads
scripts/check-service-chart.sh        # service chart: lint, render, kubeconform, schema negatives, policies
kyverno test tests/policies
scripts/check-alertmanager.py         # amtool: config, routes, Discord messages; --update rewrites the expected files
scripts/check-alert-rules.py          # promtool check + unit tests for platform/alerts (needs promtool on PATH)
scripts/check-dashboards.py           # Grafana dashboards: JSON, data source UIDs, PromQL
scripts/check-chart-policies.py   # helm template every chart in platform/apps, then kyverno apply (hook Jobs included)
scripts/kubeconform.sh \
  platform/apps platform/bootstrap platform/policies platform/alerts platform/cert-manager-issuers platform/pve-exporter \
  platform/pbs-exporter platform/proxmox-hosts
```

Full rebuild: `terraform destroy` → `terraform apply` → `ansible-playbook playbooks/k3s.yml` → `ansible-playbook playbooks/bootstrap-secrets.yml` → `ansible-playbook playbooks/argocd.yml`. After a rebuild the Argo CD admin password is regenerated in `argocd-initial-admin-secret`.

## Secrets – rules

- **Never print, log, commit or paste secret values**, including in chat or screenshots. If a secret is exposed, rotate it.
- Proxmox API token: in `infra/terraform/proxmox/terraform.tfvars` (git-ignored). Terraform user is `terraform@pve` with a least-privilege custom role `TerraformProv`. Rotate with `pveum user token remove/add`.
- k3s cluster token: in Ansible Vault (`vault.yml`). Vault password file: `~/.ansible-vault-pass` (outside the repo, also stored in a password manager).
- Terraform state (`*.tfstate`) is git-ignored and currently **local to one workstation**.
- Use `no_log: true` on Ansible tasks that handle secrets.
- In-cluster app credentials (Grafana admin) are generated by `bootstrap-secrets.yml` and live only in the cluster; a rebuild generates new ones. Charts that generate secrets with Helm `lookup` do not work under Argo CD (new value on every render): use `existingSecret` instead.
- Alertmanager's Discord webhook URL is `vault_alertmanager_discord_webhook_url` in Ansible Vault; `bootstrap-secrets.yml` writes it to the Secret `alertmanager-discord` (namespace monitoring), which Alertmanager mounts and reads as a file. Alertmanager does not start without the Secret: after a rebuild run `bootstrap-secrets.yml` before `argocd.yml`. To rotate: new webhook in Discord, `ansible-vault edit`, re-run the playbook
- Alertmanager's heartbeat URL is `vault_alertmanager_heartbeat_url` (`https://hc-ping.com/<uuid>`), written by `bootstrap-secrets.yml` to the Secret `alertmanager-heartbeat` (namespace monitoring). Alertmanager does not start without this Secret either. The check is `homelab-alerting` on Healthchecks.io (period 10 min, grace 10 min, mail to the owner; account in the password manager). Whoever has the URL can fake a healthy platform. To rotate: new check, `ansible-vault edit`, re-run the playbook, see a ping arrive in the Healthchecks.io UI (it answers `200 OK` to an unknown UUID too), delete the old check
- prometheus-pve-exporter reads the Proxmox API as `pve-exporter@pve` with the token `pve-exporter@pve!prometheus` (privilege-separated; user and token both have only `PVEAuditor` on `/`, created by hand with `pveum`). The token value is `vault_pve_exporter_token_value` in Ansible Vault; `bootstrap-secrets.yml` writes it to the Secret `pve-exporter` (namespace monitoring). To rotate: `pveum user token remove pve-exporter@pve prometheus`, `token add ... --privsep 1`, `pveum acl modify / --tokens 'pve-exporter@pve!prometheus' --roles PVEAuditor` (removing a token removes its ACL), `ansible-vault edit`, re-run the playbook, restart the exporter. Never print the vault to check a value: test its shape with `grep -c` against a pattern
- pbs-exporter reads the PBS API as `pbs-exporter@pbs` with the token `pbs-exporter@pbs!prometheus`. User and token both have only `DatastoreAudit` on `/datastore/main` and `Audit` on `/system/status` (a PBS token's rights are cut to its user's, so each ACL is set for both), created by hand with `proxmox-backup-manager`. The token value is `vault_pbs_exporter_token_value` in Ansible Vault; `bootstrap-secrets.yml` writes it to the Secret `pbs-exporter` (namespace monitoring). To rotate: `proxmox-backup-manager user delete-token pbs-exporter@pbs prometheus`, `user generate-token pbs-exporter@pbs prometheus`, the two `acl update <path> <role> --auth-id 'pbs-exporter@pbs!prometheus'` again, `ansible-vault edit`, re-run the playbook, restart the exporter. It verifies PBS's certificate (`platform/pbs-exporter/configmap.yaml`): a reinstalled PBS has a new one
- Proxmox VE and PBS post to the same Discord channel through their own webhook ("Proxmox"), stored only as the secret `webhook` (`<id>/<token>`, the part after `/api/webhooks/`) of the `discord` target on each system (`/etc/pve/priv/notifications.cfg`, PBS `notifications-priv.cfg`) and in the password manager. The target's URL holds only `{{ secrets.webhook }}`. To rotate: new webhook in Discord, edit the secret of both targets, press Test on each, delete the old webhook
- Ansible reaches the Proxmox hosts as root with its own key `~/.ssh/id_ed25519_proxmox` (passphrase, loaded by keychain in `~/.bashrc`). Its public key (comment `ansible-proxmox@homelab-platform`) is in `/etc/pve/priv/authorized_keys`, which `/root/.ssh/authorized_keys` links to on every node, so one line covers every node, future ones too. Host keys were checked against `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` on each node before they went into `~/.ssh/known_hosts`. To revoke: delete that line on any node. To rotate: new key, add the new line, test `ansible proxmox -m ansible.builtin.ping`, delete the old line
- The local CA (cert-manager signs Ingress certificates with it) lives on the workstation in `~/.homelab-ca/` (`ca.key`, `ca.crt`), outside the repo. `bootstrap-secrets.yml` creates it once and writes it to the Secret `homelab-ca` in namespace `cert-manager` on every run, so a rebuilt cluster gets the same CA and devices keep trusting it. Back up `ca.key` (password manager); if it is lost, a new CA is created and has to be trusted again. Never copy `ca.key` anywhere else; `ca.crt` is public

## Conventions

- **Protected `main`:** the ruleset `golden-path: main` (managed by `/golden-path:setup-branch-policy`) blocks direct pushes, force pushes and deletion for everyone, the owner included; there are no bypass actors. Every change goes through a PR with a green `validate` check and resolved conversations, merged by squash; the head branch is deleted after the merge. Approvals are 0 because the repo has one owner, whose merge is the approval. Break glass (e.g. CI itself is broken): an admin sets the ruleset to disabled in the repo settings, fixes, and re-enables it
- **Conventional commits:** `feat(infra): ...`, `feat(ansible): ...`, `docs: ...`, `fix: ...`
- **Issues:** portfolio-course tasks use `.github/ISSUE_TEMPLATE/task.md` (Goal, Acceptance criteria, Relevant job postings, Evidence). Each belongs to a milestone `M00 Foundation` … `M10 Operations` and carries its `module-NN` label next to one type label (`terraform`, `ansible`, `kubernetes`, `docs`, `ci`, `bug`); `adr`, `evidence`, `security` and `observability` are extra labels, `sandbox` marks experiments outside the portfolio. A module is done when its issues are closed and `docs/modules/NN-<name>.md` and its evidence exist
- **LF line endings** enforced via `.gitattributes`
- **Pin versions** (providers, k3s, charts, images). No `latest`.
- **Ansible collections come from GitHub, not Ansible Galaxy** (ADR 0052, #162): Galaxy was breached on 2026-12-07 and taken offline on 2026-12-26. `ansible/requirements.yml` uses `type: git` with the full commit of the release tag. To bump: `git ls-remote --tags <url> <tag>`, take the `<tag>^{}` line if there is one (an annotated tag), otherwise the plain line, and keep the tag in a comment. `make lint-ansible` and CI install from there; the playbooks use the copies bundled in the pipx `ansible` package (from PyPI), so a version bump also needs the same version there or the collection installed into the playbooks' path
- **Idempotency:** playbooks must be safe to re-run (`creates:`, proper modules over raw shell where possible)
- **Least privilege** for every service account and token
- **Docs go in `docs/`** as Markdown and appear on the site (https://karppimc.github.io/homelab-platform/): a new page gets a `nav` entry in `mkdocs.yml`, a new ADR only goes into `docs/adr/` and the index. CI builds the site with `mkdocs build --strict` (job `docs`), so a broken link fails the PR. Use plain Markdown and the extensions already in `mkdocs.yml`: the site moves to Zensical before Material for MkDocs reaches end of life on 2027-05-05 (ADR 0050)
- **Decisions get a record:** a choice between real alternatives gets an ADR in `docs/adr/`, written with `/golden-path:write-adr` in the PR that makes the decision (`docs/adr/README.md` is the index; a changed decision gets a new record that supersedes the old one). The README's "Design decisions" section is an index of the records, grouped by area: add the new record there too
- **Every workload must pass the Kyverno policies:** memory request + limit on every container (including init and Helm hook containers), pinned image tag, `runAsNonRoot: true` with a numeric `runAsUser` when the image sets `USER` by name. Before adding a chart, bumping a chart version or changing a policy, run `scripts/check-chart-policies.py` (CI runs it too): it renders every chart and checks all workloads, **including Helm hook Jobs**: background scans never see hooks, and a rejected hook blocks the whole sync (for Argo CD itself, that means break glass)
- **New workloads go through the namespace baseline:** add `platform/workloads/<name>.yaml` (file name = `name`) and an Application with `project: <name>`; do not use `CreateNamespace=true` or the `default` project for workloads. The baseline denies egress out of the namespace except DNS: a workload that calls something outside adds its own NetworkPolicy. Removing a workload file does not delete its namespace (`preserveResourcesOnDeletion`, `Prune=false` on the Namespace)
- **Services use the platform chart:** a service's Application takes `platform/service-chart` from this repo and `deploy/values.yaml` from the service's repo (`$values` ref); both repos go in the workload's `sourceRepos`. Change the chart, not the service, when a policy changes; `scripts/check-service-chart.sh` must pass without exceptions
- **Standard labels:** `require-standard-labels` (Deny) requires `app.kubernetes.io/name`, `part-of` and `managed-by` on Deployments, StatefulSets, DaemonSets, Jobs, CronJobs, their pod templates (and a CronJob's job template) and Pods, outside `kube-system` and `kyverno`. A chart that does not label its pods needs chart values (`podLabels` and the like) or a narrow PolicyException before it can be deployed. An ad hoc `kubectl run` pod needs the three labels too (`--labels`). `scripts/check-chart-policies.py` prints violations of audit-only policies as warnings and fails only on policies that deny
- **Every policy change comes with test cases** in `tests/policies/<policy>/`: at least one good, one bad and the edge cases. A resource that a policy must not match (excluded namespace, PolicyException) is asserted with `result: skip`; any other expected result passes silently for it
- **CI versions are pinned in one place**, the `env` block of `.github/workflows/validate.yml`: actions by commit SHA, binaries by SHA256, the CRD schema catalog and the native Kubernetes schemas by commit. `scripts/kubeconform.sh` is the only place that calls kubeconform with them. `KUBERNETES_SCHEMA_VERSION` follows `k3s_version`: bump them together. Keep the Kyverno CLI version equal to the cluster's
- CI has no vault password: `ansible-lint` runs with a placeholder password file, which is enough because the syntax check never decrypts `vault.yml`. Never add the real password as a GitHub secret for linting
- **Alerts:** everything except `Watchdog`, `InfoInhibitor` and `severity: info` goes to Discord. `Watchdog` goes to Healthchecks.io about every 5 minutes, which mails the owner 20 minutes after the last ping (ADR 0054); pause the check there before planned downtime longer than that. Failed Discord notifications hold the ping back. A new route comes with a case in `ROUTES` in `scripts/check-alertmanager.py`. New platform rules go in `platform/alerts/` as PrometheusRules, and **every rule change comes with test cases** in `tests/alerts/` (it fires when it should and stays quiet otherwise); `scripts/check-alert-rules.py` refuses an alert without a test. Also evaluate the expression against the live Prometheus before the PR: the tests use made-up series, the cluster has the real label names. Remember that `increase()` does not see a counter series that has just appeared (see the comment in `platform/alerts/kyverno.yaml`). Run `ansible-lint` through `make lint-ansible`: a plain `ansible-lint` from pipx cannot find `kubernetes.core` (bundled in the separate `ansible` environment), the target installs the pinned collections into `ansible/.ansible/collections` and points it there
- **Discord messages** come from the templates in `alertmanager.templateFiles` (kube-prometheus-stack values). After changing them, run `scripts/check-alertmanager.py --update` and read the diff of `tests/alertmanager/*.txt`: that is what the channel will show. A label that only describes the scrape (exporter pod, endpoint, instance of an exporter) does not belong in a message; drop it in the rule (`max by (...)`) or leave it out of the template's "where" list
- **Dashboards** are JSON files in `platform/dashboards/` (ADR 0055) and read-only in Grafana. To change one: edit it in the UI, which refuses to save but lets you export the JSON, replace the file, remove the numeric `id`, keep the `uid` and run `make check-dashboards`. A new file also needs an entry in `kustomization.yaml`. Data sources are referenced by UID (`prometheus`, `loki`, `alertmanager`). Do not show disk serial numbers: screenshots end up in the public repo. Dashboards from the charts stay at the root of Grafana. What violates a policy right now is in `kyverno_policy_report_result`, which kube-state-metrics makes from the PolicyReports; Kyverno's own metrics only count evaluations. Before a `sum` or `count` over kube-state-metrics series, take `max by (<what the series is about>)`, e.g. `sum(max by (node) (kube_node_status_allocatable{...}))`: while the exporter restarts, the series of its old and new pod overlap for about a minute and would be counted twice (#175). `sum(increase(...))` of a counter is the exception
- **TLS for an Ingress:** annotate it with `cert-manager.io/cluster-issuer: homelab-ca` and give `tls` a `secretName`; cert-manager creates and renews the certificate. Only `*.home.arpa` names work: the CA is name-constrained to `home.arpa`
- When triggering a sync by patching `.operation`, pass the app's `syncOptions` too (e.g. `ServerSideApply=true`); otherwise Argo CD falls back to client-side apply and large CRDs fail

## Working style

- The project owner prefers **step-by-step progression**: one step at a time, explain *why* as well as *how*, then wait for confirmation before moving on.
- Prefer teaching over doing everything silently; this is a learning and portfolio project.
- Communicate in the user's language (usually Finnish); code, comments, commits and docs in English.

## Status and roadmap

- [x] Phase 0 – Foundations: Proxmox host, networking, repo
- [x] Phase 1 – Infrastructure as code: Terraform user, cloud-init template, VM provisioning
- [x] Phase 2 – Kubernetes: 3-node k3s cluster via Terraform + Ansible
- [x] Phase 3 – GitOps: Argo CD (chart 10.10.2 / v3.5.4), app-of-apps, self-management, podinfo demo, UI via Traefik Ingress
- [x] Phase 4 – Observability: kube-prometheus-stack 92.3.0, Loki 7.3.0 (single binary), Alloy 1.13.1, podinfo ServiceMonitor
- [x] Phase 5 – Policy as code: Kyverno 3.9.1 (v1.19.1); require-memory-limits, disallow-latest-tag, require-run-as-non-root enforced (Deny, failurePolicy Fail); require-standard-labels enforced as well since #27 (Deny; also covers Jobs and CronJobs); two exceptions (Alloy runs as root; the podinfo chart cannot set the standard labels); control plane tainted
- [x] Phase 6 – Golden path: Karppimc/service-template (Go, distroless, CI with Trivy, GHCR), namespace baseline, platform service chart; Karppimc/reference-service runs in namespace `reference` (Application `reference`, values from the service repo)
- [ ] Phase 7 – Self-service CLI / Backstage

## Known gaps / TODO

- Terraform state is local → move to a remote backend before multiple people run Terraform. Until then a copy is in Keeper, which is only current if it is uploaded again after every `terraform apply` (`docs/recovery.md`)
- Backups stay on site: one USB HDD in `pve2`, no off-site copy, and the PBS VM itself is not backed up.
- The backup alerts cover the k3s VMs only: nothing alerts on a stale weekly backup of template 9000 or on a failed verify job (PBS posts that one to Discord itself). They run inside the k3s cluster, so they are silent when it is down; Healthchecks.io then reports only that alerting has stopped
- A full power-on runs the missed backups (`repeat-missed`) before the PBS VM is up: they fail with `No route to host` and post errors to Discord. Run them by hand once PBS answers (`vzdump <ids> --storage pbs-main --mode snapshot`); `repeat-missed` stays because it works when only `pve` restarts
- Prometheus and Loki keep 7 days, counted back from their newest data: if the cluster is off longer than that, their history is deleted when it starts again (happened 2026-12-05 after 9.5 days off). The PBS backups hold the VM disks, so a backup from before the shutdown can bring it back
- Corosync has a single link over the LAN. The QDevice runs on the production Pi, so updating or rebooting it costs the cluster its spare vote for that time (`ProxmoxQDeviceDown` fires after 10 minutes). The Proxmox alerts (`platform/alerts/proxmox.yaml`) depend on prometheus-pve-exporter inside the k3s cluster: if the k3s VMs are down, nothing reports the Proxmox cluster's state, only that alerting has stopped (Healthchecks.io)
- The local CA has to be imported by hand into every device's trust store (README, "TLS"); until then browsers still warn. Firefox uses its own store. The certificate alerts (`platform/alerts/certificates.yaml`) cover what cert-manager issues: nothing alerts when a certificate of Proxmox VE or PBS, or the local CA itself (10 years), expires
- `*.home.arpa` names resolve only via the Windows hosts file → proper LAN DNS (router firmware or in-cluster DNS) later
- `local-path` volumes are pinned to one node (Prometheus on k3s-worker-2, Loki on k3s-worker-1): if that node is lost, so is its data, and moving the pod means deleting the PVC → replicated storage (e.g. Longhorn) if data ever matters
- Argo CD memory limits were sized for an empty cluster and have been raised twice (controller 1Gi, repo-server 512Mi); with Kyverno added the controller idles around 460 Mi → re-check when later components are added
- The Prometheus operator's admission webhook has `failurePolicy: Ignore` (chart default): if its certificate breaks, PrometheusRules are admitted unvalidated instead of being rejected, and nothing reports it. The alert rule tests in CI are the real check
- prometheus-pve-exporter does not verify the Proxmox certificates (`PVE_VERIFY_SSL=false`): they come from the cluster's own CA. The token is read-only and the traffic stays on the LAN
- The chart policy check (`scripts/check-chart-policies.py`) sees only what `helm template` renders and the plain manifest directories: pods that an operator creates from a custom resource (Prometheus, Alertmanager) are checked only by background scans in the cluster. It also depends on the public Helm repositories being reachable from CI
- A dead Discord channel is noticed only when a notification fails (`AlertmanagerFailedToSendAlerts` then stops the heartbeat and Healthchecks.io sends a mail), not while there is nothing to send. Proxmox VE and PBS post to Discord themselves, and nothing notices if their webhook dies. Nothing watches Healthchecks.io itself. Short OOM spikes do not show in Prometheus memory graphs (30 s scrape interval).
- Argo CD polls GitHub every ~3 min; for an immediate sync use Refresh in the UI (a GitHub webhook would need a public endpoint)
