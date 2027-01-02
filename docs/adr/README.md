# Architecture decision records

One record per decision that shaped this repo: the context, the options considered, the decision and its consequences. Add one with `/golden-path:write-adr`; a changed decision gets a new record that supersedes the old one.

| # | Decision | Status | Date |
|---|---|---|---|
| 0001 | [Terraform provisions the Proxmox VMs](0001-terraform-provisions-the-proxmox-vms.md) | Accepted | 2026-10-19 |
| 0002 | [Ansible installs k3s and bootstraps the cluster](0002-ansible-installs-k3s-and-bootstraps-the-cluster.md) | Accepted | 2026-10-19 |
| 0003 | [The repository layout is kept as it grew](0003-the-repository-layout-is-kept-as-it-grew.md) | Accepted | 2026-12-14 |
| 0004 | [Proxmox VE hosts the platform, not bare-metal k3s](0004-proxmox-ve-hosts-the-platform-not-bare-metal-k3s.md) | Accepted | 2026-10-19 |
| 0005 | [VMs boot from cloud images configured by cloud-init](0005-vms-boot-from-cloud-images-configured-by-cloud-init.md) | Accepted | 2026-10-19 |
| 0006 | [Proxmox storage is ext4 with LVM-thin, not ZFS](0006-proxmox-storage-is-ext4-with-lvm-thin-not-zfs.md) | Accepted | 2026-10-19 |
| 0007 | [k3s is the Kubernetes distribution](0007-k3s-is-the-kubernetes-distribution.md) | Accepted | 2026-10-21 |
| 0008 | [Ansible configures the Proxmox hosts too](0008-ansible-configures-the-proxmox-hosts-too.md) | Accepted | 2026-12-06 |
| 0009 | [Every version is pinned](0009-every-version-is-pinned.md) | Accepted | 2026-10-21 |
| 0010 | [Production stays on a separate host](0010-production-stays-on-a-separate-host.md) | Accepted | 2026-10-19 |
| 0011 | [Two Proxmox nodes and a QDevice form the cluster](0011-two-proxmox-nodes-and-a-qdevice-form-the-cluster.md) | Accepted | 2026-12-05 |
| 0012 | [The QDevice is installed by hand](0012-the-qdevice-is-installed-by-hand.md) | Accepted | 2026-12-05 |
| 0013 | [The tie-breaker favours the node with the VMs](0013-the-tie-breaker-favours-the-node-with-the-vms.md) | Accepted | 2026-12-05 |
| 0014 | [Segmentation offloads are off on the I219-LM NIC](0014-segmentation-offloads-are-off-on-the-i219-lm-nic.md) | Accepted | 2026-12-05 |
| 0015 | [A VM's Proxmox node is one value and moving it migrates the VM](0015-a-vm-s-proxmox-node-is-one-value-and-moving-it-migrates-the.md) | Accepted | 2026-12-05 |
| 0016 | [The k3s VMs use the CPU model x86-64-v3](0016-the-k3s-vms-use-the-cpu-model-x86-64-v3.md) | Accepted | 2026-12-06 |
| 0017 | [An apply never reboots a node](0017-an-apply-never-reboots-a-node.md) | Accepted | 2026-12-06 |
| 0018 | [Internal names use home.arpa](0018-internal-names-use-home-arpa.md) | Accepted | 2026-10-19 |
| 0019 | [Ansible bootstraps Argo CD once, then Argo CD manages itself](0019-ansible-bootstraps-argo-cd-once-then-argo-cd-manages-itself.md) | Accepted | 2026-10-24 |
| 0020 | [One root Application deploys every platform component](0020-one-root-application-deploys-every-platform-component.md) | Accepted | 2026-10-24 |
| 0021 | [Argo CD runs as a lean install](0021-argo-cd-runs-as-a-lean-install.md) | Accepted | 2026-10-24 |
| 0022 | [New policies run in Audit before they deny](0022-new-policies-run-in-audit-before-they-deny.md) | Accepted | 2026-10-28 |
| 0023 | [Policies are tested like code](0023-policies-are-tested-like-code.md) | Accepted | 2026-11-13 |
| 0024 | [Charts are checked against the policies before they merge](0024-charts-are-checked-against-the-policies-before-they-merge.md) | Accepted | 2026-11-15 |
| 0025 | [One CI check gates the main branch](0025-one-ci-check-gates-the-main-branch.md) | Accepted | 2026-11-13 |
| 0026 | [The main branch is protected for everyone](0026-the-main-branch-is-protected-for-everyone.md) | Accepted | 2026-11-13 |
| 0027 | [Workloads must carry the standard labels](0027-workloads-must-carry-the-standard-labels.md) | Accepted | 2026-11-15 |
| 0028 | [Policy exceptions are narrow and live in one namespace](0028-policy-exceptions-are-narrow-and-live-in-one-namespace.md) | Accepted | 2026-10-28 |
| 0029 | [Admission fails closed](0029-admission-fails-closed.md) | Accepted | 2026-10-28 |
| 0030 | [Policies are CEL ValidatingPolicies](0030-policies-are-cel-validatingpolicies.md) | Accepted | 2026-10-28 |
| 0031 | [A namespace baseline is the landing zone of a workload](0031-a-namespace-baseline-is-the-landing-zone-of-a-workload.md) | Accepted | 2026-11-15 |
| 0032 | [Metrics and health endpoints stay off the Ingress](0032-metrics-and-health-endpoints-stay-off-the-ingress.md) | Accepted | 2026-11-17 |
| 0033 | [Services are published over HTTPS only](0033-services-are-published-over-https-only.md) | Accepted | 2026-11-17 |
| 0034 | [The platform owns the service chart](0034-the-platform-owns-the-service-chart.md) | Accepted | 2026-11-15 |
| 0035 | [The template and each service live in their own repositories](0035-the-template-and-each-service-live-in-their-own-repositories.md) | Accepted | 2026-11-15 |
| 0036 | [An image tag is the commit SHA and a release is a pull request](0036-an-image-tag-is-the-commit-sha-and-a-release-is-a-pull-reque.md) | Accepted | 2026-11-15 |
| 0037 | [The baseline sets no CPU limits](0037-the-baseline-sets-no-cpu-limits.md) | Accepted | 2026-11-15 |
| 0038 | [The control plane is tainted](0038-the-control-plane-is-tainted.md) | Accepted | 2026-10-28 |
| 0039 | [Prometheus discovers ServiceMonitors in every namespace](0039-prometheus-discovers-servicemonitors-in-every-namespace.md) | Accepted | 2026-10-25 |
| 0040 | [Secrets are created in the cluster, never committed](0040-secrets-are-created-in-the-cluster-never-committed.md) | Accepted | 2026-10-25 |
| 0041 | [Metrics use kube-prometheus-stack](0041-metrics-use-kube-prometheus-stack.md) | Accepted | 2026-10-25 |
| 0042 | [Loki runs in single-binary mode on the filesystem](0042-loki-runs-in-single-binary-mode-on-the-filesystem.md) | Accepted | 2026-10-25 |
| 0043 | [Logs carry few, stable labels](0043-logs-carry-few-stable-labels.md) | Accepted | 2026-10-25 |
| 0044 | [Ingress certificates come from a local CA](0044-ingress-certificates-come-from-a-local-ca.md) | Accepted | 2026-11-16 |
| 0045 | [Alerts go to one Discord channel](0045-alerts-go-to-one-discord-channel.md) | Accepted | 2026-11-15 |
| 0046 | [Proxmox Backup Server backs up the VMs](0046-proxmox-backup-server-backs-up-the-vms.md) | Accepted | 2026-12-05 |
| 0047 | [Recovery is planned with a recovery matrix](0047-recovery-is-planned-with-a-recovery-matrix.md) | Accepted | 2026-12-06 |
| 0048 | [The backup client cannot delete backups](0048-the-backup-client-cannot-delete-backups.md) | Accepted | 2026-12-05 |
| 0049 | [The backup disk is a virtual disk on the HDD](0049-the-backup-disk-is-a-virtual-disk-on-the-hdd.md) | Accepted | 2026-12-05 |
| 0050 | [The documentation is a MkDocs site on GitHub Pages](0050-the-documentation-is-a-mkdocs-site-on-github-pages.md) | Accepted | 2026-12-18 |
| 0051 | [New k3s VMs' host keys are verified through the guest agent](0051-new-k3s-vms-host-keys-are-verified-through-the-guest-agent.md) | Accepted | 2026-12-19 |
| 0052 | [Ansible collections are installed from GitHub pinned by commit, not from Galaxy](0052-ansible-collections-are-installed-from-github-pinned-by-comm.md) | Accepted | 2026-12-29 |
| 0053 | [natrontech/pbs-exporter reports the PBS backups to Prometheus](0053-natrontech-pbs-exporter-reports-the-pbs-backups-to-prometheu.md) | Accepted | 2026-12-29 |
| 0054 | [Healthchecks.io notices when alerting stops](0054-healthchecks-io-notices-when-alerting-stops.md) | Accepted | 2027-01-02 |
| 0055 | [Grafana dashboards are plain JSON in git](0055-grafana-dashboards-are-plain-json-in-git.md) | Accepted | 2027-01-02 |
