# homelab-platform

A self-hosted **Internal Developer Platform** built on repurposed hardware, designed to practice and demonstrate platform engineering: infrastructure as code, GitOps, policy as code, observability by default, and self-service for developers.

The goal is not just to run Kubernetes, but to build a platform where a developer can ship a new service through a paved road, and get monitoring, security guardrails and deployment automation without manual work.

> **Status:** Phase 6 (golden path) complete: a new service starts from [service-template](https://github.com/Karppimc/service-template) with code, Dockerfile and CI, gets a namespace with guardrails from one small file, and is deployed by Argo CD with the platform's service chart. [reference-service](https://github.com/Karppimc/reference-service) is the running example. See the [roadmap](#roadmap).

---

## Architecture

```mermaid
flowchart LR
    dev[Developer workstation<br/>Terraform · Ansible · kubectl]
    gh[(GitHub<br/>homelab-platform)]

    subgraph pvec[Proxmox VE cluster · homelab]
        subgraph pve[pve · Lenovo Y50-70]
            tpl[Ubuntu 24.04<br/>cloud-init template]
            subgraph k3s[k3s cluster · control plane + worker-1]
                argo[Argo CD<br/>app-of-apps]
                apps[Workloads<br/>e.g. podinfo]
                obs[Observability<br/>Prometheus · Loki · Grafana]
                kyv[Kyverno<br/>admission policies]
            end
        end
        pve2[pve2 · ThinkCentre M920q<br/>k3s-worker-2 · Proxmox Backup Server]
    end

    hdd[(USB HDD 1 TB<br/>backup datastore)]

    pi[Raspberry Pi<br/>production site, out of scope<br/>QDevice: third quorum vote]

    dev -- terraform apply<br/>API token --> pve
    pi -. quorum vote<br/>TCP 5403 .-> pvec
    pve2 -. joins as a worker .- k3s
    pve -. nightly VM backups .-> pve2
    pve2 --- hdd
    dev -- ansible-playbook<br/>bootstrap --> k3s
    dev -- git push --> gh
    tpl -. clone .-> k3s
    argo -- pull manifests --> gh
    argo -- sync and self-heal --> apps
    argo -- sync and self-heal --> obs
    apps -. metrics via ServiceMonitor<br/>logs via Alloy .-> obs
    kyv -- admit or deny --> apps
```

The production website runs on a separate Raspberry Pi and is intentionally kept out of this platform. Experimentation and production do not share infrastructure. The Pi's only part in the platform is a small daemon, installed by hand, that gives the two-node Proxmox cluster its third quorum vote; nothing from this repository runs on or deploys to it.

## Hardware

| Component | `pve` | `pve2` |
|---|---|---|
| Model | Lenovo Y50-70 (2014 laptop) | Lenovo ThinkCentre M920q (mini PC) |
| CPU | Intel Core i7-4720HQ, 4 cores / 8 threads | Intel Core i5-9400T, 6 cores / 6 threads |
| Memory | 16 GB | 16 GB |
| Storage | 1 TB SATA SSD (ext4 + LVM-thin) | 512 GB SATA SSD (ext4 + LVM-thin) |
| Hypervisor | Proxmox VE 9 | Proxmox VE 9 |
| Backup storage | – | 1 TB SSHD over USB 3 (Proxmox Backup Server datastore) |

The two nodes form one Proxmox cluster; a Raspberry Pi acts as the QDevice, the third vote that keeps the cluster writable when one node is down.

Running a platform on a decade-old laptop is a deliberate constraint: it forces resource-conscious decisions about what each component actually needs. The second node adds capacity without lifting that constraint: one k3s worker runs on it, and every VM's node is a single value in Terraform.

## Tech stack

| Layer | Tool | Status |
|---|---|---|
| Virtualization | Proxmox VE | ✅ |
| Backups | Proxmox Backup Server | ✅ |
| Infrastructure as code | Terraform + `bpg/proxmox` provider | ✅ |
| VM provisioning | Ubuntu cloud images + cloud-init | ✅ |
| Configuration management | Ansible + Ansible Vault | ✅ |
| Kubernetes | k3s (3 nodes) | ✅ |
| GitOps | Argo CD | ✅ |
| Observability | Prometheus, Grafana, Loki, Alloy | ✅ |
| Policy as code | Kyverno (CEL ValidatingPolicy) | ✅ |
| Golden path | Service template (Go, distroless, GitHub Actions, Trivy, GHCR), namespace baseline, service chart | ✅ |
| Self-service | Platform CLI / Backstage | 🔜 |

## Repository structure

```
homelab-platform/
├── infra/
│   └── terraform/
│       ├── proxmox/      # VM provisioning on Proxmox (root configuration)
│       └── modules/      # reusable modules (k3s-node: one k3s VM)
├── ansible/
│   ├── inventory/        # hosts and group_vars (secrets in Ansible Vault)
│   └── playbooks/        # k3s installation, Argo CD bootstrap
├── platform/
│   ├── bootstrap/        # root Application (app-of-apps), applied once
│   ├── apps/             # one Argo CD Application per platform component
│   ├── argocd/           # Argo CD Helm values
│   ├── demo/             # podinfo demo app values
│   ├── cert-manager/     # cert-manager Helm values
│   ├── cert-manager-issuers/  # ClusterIssuer for the local CA
│   ├── kyverno/          # Kyverno Helm values
│   ├── policies/         # Kyverno ValidatingPolicies (CEL)
│   ├── alerts/           # PrometheusRules for Argo CD and Kyverno
│   ├── monitoring/       # kube-prometheus-stack, Loki and Alloy values
│   ├── namespace-baseline/  # Helm chart: namespace, quota, network policies, Argo CD project
│   ├── service-chart/    # Helm chart: Deployment, Service and ServiceMonitor for a service
│   └── workloads/        # one file per workload, deployed with the baseline chart
├── tests/
│   ├── policies/         # Kyverno CLI test cases: good, bad and edge-case pods per policy
│   └── alerts/           # promtool unit tests for the alert rules
├── scripts/              # CI checks that also run on the workstation: chart policies, namespace baseline, service chart
├── .github/workflows/    # validate: static checks on every pull request
├── .gitattributes
├── .gitignore
└── README.md
```

## Getting started

### Prerequisites

- Proxmox VE host with a cloud-init VM template (ID `9000`)
- Terraform 1.16 or newer (`~> 1.16`)
- Ansible (with the `kubernetes` Python library), kubectl and Helm 3
- An SSH key pair (`~/.ssh/id_ed25519.pub`)
- A Proxmox API token for a dedicated Terraform user (see [Security](#security))
- An Ansible Vault password file at `~/.ansible-vault-pass`

### 1. Provision VMs

```bash
cd infra/terraform/proxmox

# Secrets live in a git-ignored file: copy the example and fill in the token
cp terraform.tfvars.example terraform.tfvars

terraform init
terraform plan
terraform apply
```

Terraform clones the template, injects the SSH key through cloud-init, and outputs each VM's IP address via the QEMU guest agent.

### 2. Install k3s

```bash
cd ansible
ansible all -m ping
ansible-playbook playbooks/k3s.yml
```

The playbook installs a pinned k3s version on the control plane, joins the workers with the cluster token from Ansible Vault, and fetches a kubeconfig to `~/.kube/homelab.yaml`.

### 3. Verify

```bash
export KUBECONFIG=~/.kube/homelab.yaml
kubectl get nodes -o wide
```

### 4. Bootstrap secrets and Argo CD

```bash
cd ansible
ansible-playbook playbooks/bootstrap-secrets.yml
ansible-playbook playbooks/argocd.yml
```

`bootstrap-secrets.yml` generates in-cluster credentials (such as the Grafana admin password) once, so they never touch Git.

Installs a pinned Argo CD Helm chart with the values in `platform/argocd/` and applies the root Application. From then on Argo CD deploys everything under `platform/apps/` from Git, including its own upgrades.

The UI is published on the LAN only, through Traefik at `https://argocd.home.arpa`. Point the name at any node IP in your hosts file (for example `192.168.1.230 argocd.home.arpa`). As a fallback that bypasses the Ingress:

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:80   # http://localhost:8080
```

Grafana is published the same way at `https://grafana.home.arpa`.

### TLS

The Ingresses get their certificates from cert-manager, signed by the platform's own CA. `bootstrap-secrets.yml` creates the CA once on the workstation (`~/.homelab-ca/`, outside the repository) and writes it into the cluster, so a rebuilt cluster keeps the same CA. The CA is name-constrained to `home.arpa`: a device that trusts it accepts its certificates for platform names only.

Trust the CA once per device. On Windows, from WSL:

```bash
cp ~/.homelab-ca/ca.crt /mnt/c/Users/<you>/Downloads/homelab-ca.crt
```

and then in PowerShell (current user's store, no administrator rights needed):

```powershell
certutil -user -addstore Root "$env:USERPROFILE\Downloads\homelab-ca.crt"
```

Chrome and Edge use the Windows store; Firefox has its own. A new Ingress gets a certificate with one annotation and a secret name:

```yaml
metadata:
  annotations:
    cert-manager.io/cluster-issuer: homelab-ca
spec:
  tls:
    - secretName: my-service-tls
      hosts: [my-service.home.arpa]
```

The whole environment can be torn down and rebuilt from scratch with `terraform destroy`, `terraform apply` and the playbooks.

## Onboarding a workload

A workload gets a landing zone: a namespace that arrives with its guardrails. Onboarding is two small files in a pull request.

**1. Describe the workload** in `platform/workloads/<name>.yaml`:

```yaml
name: shop                 # namespace and Argo CD project
owner: team-shop           # label on the namespace
quota: small               # small, medium or large
sourceRepos:               # where its Applications may deploy from
  - https://github.com/example/shop-deploy.git
```

An ApplicationSet turns the file into an Application that deploys the `platform/namespace-baseline` chart:

| Resource | What the workload gets |
|---|---|
| Namespace | Standard labels, owner and quota size as labels |
| ResourceQuota | CPU and memory requests, memory limits and pod count by size (`small`: 500m CPU, 512Mi requests, 1Gi limits, 10 pods; `medium` and `large` are two and four times that) |
| LimitRange | Default requests and memory limit for containers that set none |
| NetworkPolicies | Default deny in both directions; allowed: DNS, traffic inside the namespace, ingress from Traefik and from Prometheus |
| Argo CD AppProject | Deploys only from the listed repositories, only into this namespace, no cluster-scoped resources, and cannot change the quota or the limit range |

**2. Add an Argo CD Application** in `platform/apps/<name>.yaml` with `project: <name>` and the namespace as destination. `platform/apps/demo.yaml` with `platform/workloads/demo.yaml` shows it for a third-party Helm chart; `platform/apps/reference.yaml` with `platform/workloads/reference.yaml` shows it for a service built from the template.

### Deploying a service with the platform chart

A service does not write its own Deployment, Service and ServiceMonitor. The chart `platform/service-chart` renders them from a values file that lives in the service's repository:

```yaml
# deploy/values.yaml in the service's repository
name: shop
image:
  repository: ghcr.io/example/shop
  tag: 3f2c1e9a...          # the commit the image was built from; never latest
port: 8080
resources:
  requests: { cpu: 10m, memory: 32Mi }
  limits: { memory: 64Mi }
```

The chart adds what the policies ask for, so a service passes them by construction: the standard labels on the Deployment and its pods, `runAsNonRoot` with a numeric user, a read-only root filesystem, no privilege escalation and no capabilities, readiness and liveness probes on `/readyz` and `/healthz`, and a ServiceMonitor for `/metrics`. The schema rejects a missing image, the `latest` tag and missing memory settings before anything reaches the cluster.

The Application combines the chart from this repository with the values from the service's repository (both listed in `sourceRepos` of the workload file):

```yaml
spec:
  project: shop
  sources:
    - repoURL: https://github.com/karppimc/homelab-platform.git
      targetRevision: main
      path: platform/service-chart
      helm:
        releaseName: shop
        valueFiles:
          - $values/deploy/values.yaml
    - repoURL: https://github.com/example/shop.git
      targetRevision: main
      ref: values
  destination:
    server: https://kubernetes.default.svc
    namespace: shop
```

A new version is released by changing `image.tag` in the service's repository.

To publish a service on the LAN, set a host name in its values:

```yaml
ingress:
  host: shop.home.arpa
```

The chart then adds an Ingress for Traefik with a certificate from the platform CA. It answers on HTTPS only; plain HTTP is not routed. The schema accepts only `*.home.arpa` names, because the CA signs nothing else, and the name has to resolve to a cluster node (today through the hosts file). Without `ingress.host` the service is reachable only inside the cluster.

The endpoints that belong to the platform are not published: `/metrics`, `/healthz` and `/readyz` (or the paths set in `metrics.path` and `health`) answer 403 through the Ingress. The chart routes exactly those paths through a Traefik Middleware that refuses every request. Prometheus and the kubelet reach the pod directly, so scraping and probes are not affected.

### Starting a new service

[service-template](https://github.com/Karppimc/service-template) is a GitHub template repository with everything a service needs before it has any business logic: a Go HTTP server with `/healthz`, `/readyz` and `/metrics`, a Dockerfile that builds a distroless non-root image with pinned base images, `deploy/values.yaml` for the chart above, and a CI pipeline that tests, builds, smoke-tests and scans the image, pushes it to GHCR tagged with the commit SHA, and runs this repository's `scripts/check-service-chart.sh` on the service's values, so a value the platform would refuse fails in the service's pull request.

[reference-service](https://github.com/Karppimc/reference-service) was created from it and runs in the namespace `reference`: the template's README lists the steps.

What the baseline does not do for you: traffic leaving the namespace (an external API, a database elsewhere) is denied until the workload adds its own NetworkPolicy, and removing the workload file leaves the namespace in place on purpose; deleting it is a deliberate, manual step.

## Alerting

Alertmanager sends platform alerts to one Discord channel. The webhook URL is a secret: it lives in Ansible Vault, `bootstrap-secrets.yml` writes it into the cluster, and Alertmanager reads it from a mounted file, so it is never in Git or in the Alertmanager configuration.

**What alerts exist**

| Source | Rules | Examples |
|---|---|---|
| kube-prometheus-stack defaults | 134 (32 critical, 93 warning, 7 info) | `KubePodCrashLooping`, `KubeNodeNotReady`, `KubeNodePressure` (memory, disk and PID pressure), `NodeFilesystemAlmostOutOfSpace`, `TargetDown`, `KubePersistentVolumeFillingUp` |
| `platform/alerts/argocd.yaml` | 3 | An application is Degraded for 10 minutes or OutOfSync for 15; the application metrics are missing |
| `platform/alerts/kyverno.yaml` | 2 | A denying policy rejected a request; the background scan found a resource that violates a denying policy |

Rules for the control-plane components that k3s runs inside one process (etcd, scheduler, controller manager, kube-proxy) are switched off: there is nothing to scrape, so they would only produce false alarms.

The platform's own rules are tested like the policies: `tests/alerts/` has `promtool` unit tests for each rule (it fires in the situation it is for and stays quiet otherwise), CI runs them, and a rule without a test fails the build. A wrong alert expression gives no error; the alert just never fires, so this is the only place such a mistake shows up.

**Where they go**

| Alerts | Receiver |
|---|---|
| `Watchdog` (always firing, proves the pipeline works), `InfoInhibitor`, everything with `severity: info` | Nowhere |
| Everything else, grouped by alert name and namespace, repeated every 12 hours while firing, with a message when resolved | Discord |

Before this, every alert went to a receiver called `null`: the rules fired and nobody heard them.

**What a message looks like**

Alertmanager's default Discord message lists every label of every alert, a dozen of them for a real alert. The platform's templates show what is broken, where, how bad and since when, and link the runbook when the rule has one:

```
[FIRING:9] KubePodCrashLooping · reference
**Pod is crash looping.**
Pod reference/reference-service-dcc855c6d-00000 (reference-service) is in waiting state (reason: "CrashLoopBackOff") on cluster .
`namespace=reference` `pod=reference-service-dcc855c6d-00000` `container=reference-service` · warning · since 2026-11-17 09:00 UTC · [runbook](...)
...
Showing 6 of 9 alerts in this group; the rest are in Alertmanager.
```

At most six alerts are listed per message, which keeps a group within Discord's limit of 4096 characters. `tests/alertmanager/` holds realistic notification data and the exact title and message expected for each; CI renders the templates with `amtool` and compares, because a broken template does not fail a sync, it makes Alertmanager fail to send.

**Testing the pipeline**

A test alert is added with `amtool`, which ships in the Alertmanager image. It takes the same route as a real alert and resolves by itself after five minutes:

```bash
kubectl -n monitoring exec alertmanager-kube-prometheus-stack-alertmanager-0 -c alertmanager -- \
  amtool alert add PlatformTestAlert severity=warning namespace=monitoring \
  --annotation='summary="Test alert from the platform: the route to Discord works"' \
  --end="$(date -u -d '+5 minutes' +%Y-%m-%dT%H:%M:%SZ)" \
  --alertmanager.url=http://localhost:9093
```

The message appears in the Discord channel after the group wait of 30 seconds, and a "resolved" message follows when the alert ends. To see whether the notification left Alertmanager, look at its own counters: `alertmanager_notifications_total{integration="discord"}` goes up by one, and `alertmanager_notifications_failed_total{integration="discord"}` stays at zero.

Posting the alert as JSON through the API server proxy (`kubectl create --raw`) does not work: the request is rejected with `UnsupportedMediaType`.

## Security

Security is treated as a platform feature, not an afterthought.

- **Least privilege.** Terraform authenticates as a dedicated `terraform@pve` user with a custom role scoped to VM and datastore operations, never as `root`.
- **Token-based auth.** API tokens instead of passwords, so access can be revoked or rotated without touching user accounts.
- **Secrets stay out of Git.** `*.tfvars` and Terraform state are git-ignored. The k3s cluster token is encrypted with Ansible Vault, and tasks that handle it use `no_log`. Exposed credentials are rotated, not reused.
- **Key-only SSH.** VMs accept SSH keys injected by cloud-init; there are no passwords to leak or brute-force.
- **Reproducible images.** The VM template has a cleared `machine-id` so every clone gets a unique identity.

## Design decisions

| Decision | Reasoning |
|---|---|
| [Proxmox instead of bare-metal k3s](docs/adr/0004-proxmox-ve-hosts-the-platform-not-bare-metal-k3s.md) | Terraform can provision real infrastructure, and the cluster can be destroyed and rebuilt in minutes |
| [Cloud images instead of ISO installs](docs/adr/0005-vms-boot-from-cloud-images-configured-by-cloud-init.md) | No manual installation steps; configuration happens at boot through cloud-init |
| [ext4 + LVM-thin instead of ZFS](docs/adr/0006-proxmox-storage-is-ext4-with-lvm-thin-not-zfs.md) | ZFS write amplification is a poor fit for a consumer QLC SSD |
| [k3s instead of kubeadm](docs/adr/0007-k3s-is-the-kubernetes-distribution.md) | CNCF-conformant Kubernetes with a fraction of the control-plane overhead; on 16 GB of RAM the savings go to observability and platform workloads instead |
| Terraform for VMs, Ansible for node configuration ([0001](docs/adr/0001-terraform-provisions-the-proxmox-vms.md), [0002](docs/adr/0002-ansible-installs-k3s-and-bootstraps-the-cluster.md)) | Each tool does what it is best at: Terraform manages infrastructure lifecycle and state, Ansible handles idempotent OS and software configuration |
| [The Proxmox hosts are configured by Ansible too](docs/adr/0008-ansible-configures-the-proxmox-hosts-too.md) | What is not in the cluster's shared `/etc/pve` (package repositories, a NIC workaround, the QDevice client) lives in a role, so a rebuilt or new node gets the same setup in one run. It was written against the hosts as they were set up by hand and proven with `--check --diff` showing no change. Ansible logs in as root, as Proxmox itself does, with a dedicated key held in the cluster-wide `authorized_keys`: one line to add a node, one line to revoke. Creating and joining the cluster stay manual: they happen once and cannot be repeated safely |
| [Argo CD bootstrapped by Ansible](docs/adr/0019-ansible-bootstraps-argo-cd-once-then-argo-cd-manages-itself.md) | Argo CD cannot install itself, so Ansible does the first Helm install; after that Argo CD manages platform components from Git |
| [App-of-apps](docs/adr/0020-one-root-application-deploys-every-platform-component.md) | A single root Application watches `platform/apps/`; adding a component is a Git commit, not a manual `kubectl apply` |
| kube-prometheus-stack over lighter alternatives | The de facto standard for Kubernetes metrics, with ready-made dashboards and alerts; the cluster has room for it, unlike in later phases |
| Loki in single-binary mode on the filesystem | One pod, no object storage or memcached caches; the scalable modes cost more memory than the whole log volume justifies here |
| Few, stable log labels | Alloy attaches only namespace, pod, container, node and app; anything high-cardinality stays in the log line to keep Loki's index small |
| A local CA instead of self-signed certificates | cert-manager signs every Ingress certificate with one CA that lives outside the cluster and outside Git, so it survives a rebuild and is trusted once per device. It is name-constrained to `home.arpa`, which limits what a leaked key could be used for. Let's Encrypt is not an option: `home.arpa` is not a public domain |
| Alerts must reach a person | Alertmanager routes everything above info level to one Discord channel; an alert nobody receives is not monitoring. One channel on purpose: with one person on call, routing by team would only add places to forget to look. The webhook URL comes from Ansible Vault through a mounted Secret, not from Git |
| [Audit before Enforce](docs/adr/0022-new-policies-run-in-audit-before-they-deny.md) | Policies first ran in Audit/Warn mode; every finding was fixed or given an exception before switching to Deny, so enforcement broke nothing. Helm hook Jobs were checked separately because background scans never see them |
| [Policies are tested like code](docs/adr/0023-policies-are-tested-like-code.md) | Every policy has good, bad and edge-case pods under `tests/policies/`, run with `kyverno test` in CI using the same Kyverno version as the cluster; a policy change that would let a bad pod through, or widen an exception, fails the pull request |
| [Charts are checked against the policies before they are merged](docs/adr/0024-charts-are-checked-against-the-policies-before-they-merge.md) | CI renders every chart with the version and values from its Argo CD Application and applies the Kyverno policies to the workloads, Helm hook Jobs included. Policies that deny fail the pull request; policies still in Audit are printed as warnings. Background scans never see hook Jobs, and a rejected hook blocks the whole sync, so a chart upgrade that breaks a policy has to fail the pull request, not the cluster |
| [One required CI check](docs/adr/0025-one-ci-check-gates-the-main-branch.md) | The `validate` workflow runs Terraform, Ansible, YAML and Kubernetes checks as separate jobs, and a final `validate` job passes only if all of them did; branch protection requires that single name, so jobs can change without touching the ruleset. No job needs credentials or network access to the homelab |
| [Protected `main`, no bypass](docs/adr/0026-the-main-branch-is-protected-for-everyone.md) | Argo CD deploys whatever lands on `main`, so a commit there is a deployment. A ruleset allows changes only through a pull request with a green `validate` check, squash-merged; nobody can push directly or force push, the owner included, so the cluster only ever runs validated commits |
| [Standard labels as a policy, audited first](docs/adr/0027-workloads-must-carry-the-standard-labels.md) | `require-standard-labels` requires `app.kubernetes.io/name`, `part-of` and `managed-by` on Deployments, StatefulSets, DaemonSets, Jobs, CronJobs (including their pod templates) and Pods. It ran in Audit first: most third-party charts label the controller but not the pods, so the findings were fixed through chart values, or given a narrow exception where the chart offers none, before it was switched to Deny. Jobs are matched themselves because a Job whose pods are rejected is created fine and then never completes, which would block an Argo CD sync without an error |
| [A namespace baseline as the landing zone](docs/adr/0031-a-namespace-baseline-is-the-landing-zone-of-a-workload.md) | A workload is one small file (name, owner, quota size, source repositories); an ApplicationSet deploys a local Helm chart with it: namespace, ResourceQuota, LimitRange, default-deny NetworkPolicies and an Argo CD AppProject limited to that namespace. A Helm chart rather than Kustomize, because name and quota size are parameters, not patches. Removing the file never deletes the namespace |
| [Metrics and health endpoints stay private](docs/adr/0032-metrics-and-health-endpoints-stay-off-the-ingress.md) | A plain Ingress cannot exclude paths, so the chart adds a second Ingress for exactly those paths with a high router priority and a Traefik Middleware that answers 403. Chosen over a separate admin port in every service: it fixes every service in one chart, without changing the service contract, at the price of depending on Traefik |
| [Services are published over HTTPS only](docs/adr/0033-services-are-published-over-https-only.md) | An Ingress from the service chart is attached to Traefik's `websecure` entry point and always gets a certificate, so a service on the paved road cannot be published unencrypted by accident |
| [A platform-owned service chart](docs/adr/0034-the-platform-owns-the-service-chart.md) | Services supply a values file; the platform's chart renders the Deployment, Service and ServiceMonitor with the labels, security context, probes and metrics the policies ask for. A policy change is then fixed in one chart instead of in every service's copy of a template, and CI proves the chart passes every policy without an exception |
| [Template and services in their own repositories](docs/adr/0035-the-template-and-each-service-live-in-their-own-repositories.md) | The template is a GitHub template repository and each service is its own repository with its own CI, as a team's service would be; this repository holds only what the platform owns (the baseline, the chart, the policies) plus two small files per workload |
| [Image tag is the commit SHA; a release is a pull request](docs/adr/0036-an-image-tag-is-the-commit-sha-and-a-release-is-a-pull-reque.md) | CI pushes one image per commit on `main` and never overwrites a tag. Deploying is a reviewed change of `image.tag` in the service's repository, which Argo CD picks up; rollback is a revert |
| [No CPU limits in the baseline](docs/adr/0037-the-baseline-sets-no-cpu-limits.md) | The quota counts CPU requests but not CPU limits, and the LimitRange sets no default CPU limit: a CPU limit throttles a container that has idle cores next to it, while a memory limit protects the node |
| [Narrow, centralised policy exceptions](docs/adr/0028-policy-exceptions-are-narrow-and-live-in-one-namespace.md) | Exceptions target one policy and one workload (Alloy must run as root to read node log files; the third-party podinfo chart cannot set the standard labels) and are honoured only in the `kyverno` namespace, so teams cannot exempt themselves |
| [Fail-closed admission](docs/adr/0029-admission-fails-closed.md) | `failurePolicy: Fail`: if Kyverno is down, matching resources are rejected rather than admitted unchecked; `kube-system` and `kyverno` are excluded so the cluster can always recover |
| [CEL ValidatingPolicy over ClusterPolicy](docs/adr/0030-policies-are-cel-validatingpolicies.md) | Kyverno 1.19 deprecates ClusterPolicy; CEL is also what Kubernetes' built-in ValidatingAdmissionPolicy uses |
| [Tainted control plane](docs/adr/0038-the-control-plane-is-tainted.md) | k3s schedules workloads on its server by default; with 4 GB and a CRD-heavy API server that risks taking down cluster management, so only system components and node agents may run there |
| [Cluster-wide ServiceMonitor discovery](docs/adr/0039-prometheus-discovers-servicemonitors-in-every-namespace.md) | Prometheus picks up monitors from any namespace, so a service opts into monitoring by shipping a ServiceMonitor, with no change to the monitoring stack |
| [Generated secrets instead of committed ones](docs/adr/0040-secrets-are-created-in-the-cluster-never-committed.md) | The repo is public; Ansible creates credentials once in the cluster until Sealed Secrets or SOPS is introduced |
| [Lean Argo CD install](docs/adr/0021-argo-cd-runs-as-a-lean-install.md) | Dex and notifications disabled, single replicas and memory limits on every component; HA brings nothing on a single physical host |
| [Pinned versions everywhere](docs/adr/0009-every-version-is-pinned.md) | Providers, k3s and (later) charts and images are pinned, so a rebuild produces the same platform as last time |
| [Separate production host](docs/adr/0010-production-stays-on-a-separate-host.md) | A broken experiment should never take down a live site |
| [Two Proxmox nodes plus a QDevice, not three nodes](docs/adr/0011-two-proxmox-nodes-and-a-qdevice-form-the-cluster.md) | Two nodes alone have no majority: losing either one leaves the other read-only, unable to start or change VMs. A QDevice on the existing Raspberry Pi gives the third vote for a few megabytes of RAM, where a third node would cost hardware and power. The Pi only votes: it holds no VMs and no cluster configuration |
| [The QDevice is installed by hand](docs/adr/0012-the-qdevice-is-installed-by-hand.md) | The Pi is production and stays outside this repository's automation. Its whole footprint is one Debian package; the root SSH access that `pvecm qdevice setup` needs is granted with a key limited to one source IP and removed right after |
| [Tie-breaker favours the node with the VMs](docs/adr/0013-the-tie-breaker-favours-the-node-with-the-vms.md) | With the `ffsplit` algorithm and the lowest-node-ID tie-breaker, a split between the two nodes leaves `pve`, which runs the k3s VMs, with quorum |
| Proxmox Backup Server for VM backups | Backups are incremental and deduplicated, so a nightly run of every VM adds only the changed chunks to a slow USB disk, where plain `vzdump` files to an NFS share would copy every disk in full each night. Integrity is checked on a schedule (verify), and old backups are pruned by the server. It runs as its own VM so the hypervisors stay hypervisors, and a restore was tested before the setup counted as done |
| A recovery matrix instead of more backup jobs | PBS already captures the k3s datastore inside the control plane VM, so datastore snapshots through Ansible would only duplicate it. What a recovery really missed was the state outside the cluster: the vault password, the CA key and the Terraform state lived on one workstation. `docs/recovery.md` lists every piece of state with its backup and restore, and the control plane restore was tested before it counted |
| The backup client cannot delete backups | Proxmox reaches PBS with a token that may only back up and restore (`DatastoreBackup`); pruning runs on the server. A compromised node can add backups but cannot remove the old ones |
| The backup disk is a virtual disk, not a passthrough | Passing a host disk to a VM needs root, which the Terraform token is not. LVM storage on the HDD with one large virtual disk keeps the whole VM in code and gives PBS the same disk |
| [Segmentation offloads off on the M920q's NIC](docs/adr/0014-segmentation-offloads-are-off-on-the-i219-lm-nic.md) | The Intel I219-LM's e1000e driver is known to hang under load with TSO/GSO enabled; a hung NIC drops the node out of the cluster, while doing the work in software costs little CPU at 1 Gbit/s |
| [A VM's node is one value; moving it is a migration](docs/adr/0015-a-vm-s-proxmox-node-is-one-value-and-moving-it-migrates-the.md) | Each VM in `k3s_nodes` names its Proxmox node, and the module sets `migrate = true`: a change moves the VM with its disk instead of the provider's default of destroying and re-creating it, which would lose a worker's local volumes. The template stays on one node; VMs for the other are cloned there and migrated, because local storage cannot be cloned across nodes |
| [A common CPU model instead of `host`](docs/adr/0016-the-k3s-vms-use-the-cpu-model-x86-64-v3.md) | `host` passes each machine's own CPU to the VM, so a running VM cannot move between the 2014 laptop and the 2018 mini PC. `x86-64-v3` is the newest model both support: the VMs keep AVX2 and FMA and live-migrate between the nodes with a pause of tens of milliseconds |
| [An apply never reboots a node](docs/adr/0017-an-apply-never-reboots-a-node.md) | The provider may reboot a VM to apply a change; one CPU change on every node would then restart the whole k3s cluster at once. Terraform only stores such changes as pending in Proxmox, and they are rolled out one drained node at a time |
| [`.home.arpa` for internal names](docs/adr/0018-internal-names-use-home-arpa.md) | Reserved for home networks (RFC 8375), so it never collides with a real domain |

The reasoning behind each decision, with the options considered and the consequences, is moving into architecture decision records in [`docs/adr/`](docs/adr/README.md).

## Roadmap

- [x] **Phase 0 – Foundations:** Proxmox host, networking, repository
- [x] **Phase 1 – Infrastructure as code:** Terraform user, cloud-init template, VM provisioning
- [x] **Phase 2 – Kubernetes:** 3-node k3s cluster provisioned from code
- [x] **Phase 3 – GitOps:** Argo CD app-of-apps managing all platform components
- [x] **Phase 4 – Observability by default:** Prometheus, Grafana and Loki; every service gets metrics and logs automatically
- [x] **Phase 5 – Policy as code:** Kyverno guardrails (resource limits, no `latest` tags, no root containers, standard labels)
- [x] **Phase 6 – Golden path:** service template with Dockerfile, CI pipeline and health checks; namespace baseline; platform service chart; reference service running
- [ ] **Phase 7 – Self-service:** one command to create a new service, repository and deployment

## Author

**Santeri Karppinen** – IT & cybersecurity, working toward platform and cloud engineering.
