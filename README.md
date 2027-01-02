# homelab-platform

A self-hosted **Internal Developer Platform** built on repurposed hardware, designed to practice and demonstrate platform engineering: infrastructure as code, GitOps, policy as code, observability by default, and self-service for developers.

The goal is not just to run Kubernetes, but to build a platform where a developer can ship a new service through a paved road, and get monitoring, security guardrails and deployment automation without manual work.

> **Status:** Phase 6 (golden path) complete: a new service starts from [service-template](https://github.com/Karppimc/service-template) with code, Dockerfile and CI, gets a namespace with guardrails from one small file, and is deployed by Argo CD with the platform's service chart. [reference-service](https://github.com/Karppimc/reference-service) is the running example. See the [roadmap](#roadmap).

---


**Documentation site:** [karppimc.github.io/homelab-platform](https://karppimc.github.io/homelab-platform/) (onboarding, runbooks, decision records).


## Platform charter

The platform team owns the platform, not the workloads: a team brings its code and gets an environment, guardrails and tooling without manual work from the platform team ("you build it, you run it"). The [charter](docs/charter.md) lists what the platform provides, what a workload team owns, and how a workload comes onto the platform; the podinfo demo and reference-service are workloads on the platform, not part of it.

## Skills and evidence

What platform and cloud engineering roles ask for, and where this repository shows it. Every link goes to code, a merged pull request, a CI run or a document in this repository. The same table is on the site's [Portfolio](https://karppimc.github.io/homelab-platform/portfolio/) page.

<!-- Keep in step with docs/portfolio.md (same rows, absolute links there). -->
| Job requirement | Evidence | Links |
|---|---|---|
| Infrastructure as code (Terraform) | Every VM, including the backup server, is declared in Terraform with the bpg/proxmox provider; one reusable module per k3s node; moving a VM between hosts is one value and a live migration | [infra/terraform/](infra/terraform), [k3s-node module](infra/terraform/modules/k3s-node), [#21](https://github.com/Karppimc/homelab-platform/pull/21), [#61](https://github.com/Karppimc/homelab-platform/pull/61), [#63](https://github.com/Karppimc/homelab-platform/pull/63) |
| Configuration management (Ansible) | Playbooks install k3s, create the in-cluster Secrets from Ansible Vault and bootstrap Argo CD; a role keeps the Proxmox hosts' repositories, NIC workaround, QDevice client, no-sleep settings and metrics exporters in code | [ansible/playbooks/](ansible/playbooks), [proxmox_host role](ansible/roles/proxmox_host), [#76](https://github.com/Karppimc/homelab-platform/pull/76), [#141](https://github.com/Karppimc/homelab-platform/pull/141) |
| Virtualisation and clustering | Two-node Proxmox VE cluster with a QDevice for quorum, a common CPU model and tested live migration (37 ms downtime) | [ADR 0011](docs/adr/0011-two-proxmox-nodes-and-a-qdevice-form-the-cluster.md), [ADR 0016](docs/adr/0016-the-k3s-vms-use-the-cpu-model-x86-64-v3.md), [#60](https://github.com/Karppimc/homelab-platform/pull/60), [#74](https://github.com/Karppimc/homelab-platform/pull/74), [#75](https://github.com/Karppimc/homelab-platform/pull/75) |
| Kubernetes | Three-node k3s cluster with a tainted control plane; the platform runs Traefik, cert-manager, Kyverno, Prometheus, Loki and Alloy | [ADR 0007](docs/adr/0007-k3s-is-the-kubernetes-distribution.md), [ADR 0038](docs/adr/0038-the-control-plane-is-tainted.md), [playbooks/k3s.yml](ansible/playbooks/k3s.yml) |
| GitOps (Argo CD) | One root Application deploys every platform component from main; Argo CD manages its own installation after a one-time bootstrap | [platform/apps/](platform/apps), [bootstrap/root.yaml](platform/bootstrap/root.yaml), [ADR 0019](docs/adr/0019-ansible-bootstraps-argo-cd-once-then-argo-cd-manages-itself.md), [ADR 0020](docs/adr/0020-one-root-application-deploys-every-platform-component.md) |
| Policy as code (Kyverno) | Four enforced policies (memory limits, pinned tags, non-root, standard labels) with CLI tests for each; every chart is rendered and checked against them before it merges, Helm hooks included | [platform/policies/](platform/policies), [tests/policies/](tests/policies), [#23](https://github.com/Karppimc/homelab-platform/pull/23), [#29](https://github.com/Karppimc/homelab-platform/pull/29) |
| Observability | Metrics, logs and alerts by default: kube-prometheus-stack, Loki and Alloy; platform alert rules with promtool unit tests; Proxmox metrics and alerts, disk health and temperatures of the hosts; readable Discord messages tested in CI | [platform/alerts/](platform/alerts), [tests/alerts/](tests/alerts), [#43](https://github.com/Karppimc/homelab-platform/pull/43), [#49](https://github.com/Karppimc/homelab-platform/pull/49), [#72](https://github.com/Karppimc/homelab-platform/pull/72) |
| Backups and recovery | Proxmox Backup Server with daily, deduplicated VM backups, and the client token cannot delete or prune them; a recovery matrix with runbooks; restore and a control plane recovery tested | [docs/recovery.md](docs/recovery.md), [ADR 0046](docs/adr/0046-proxmox-backup-server-backs-up-the-vms.md), [#63](https://github.com/Karppimc/homelab-platform/pull/63), [#77](https://github.com/Karppimc/homelab-platform/pull/77), [#79](https://github.com/Karppimc/homelab-platform/pull/79) |
| CI/CD | One required check (validate) runs Terraform, Ansible, Kubernetes, policy, alert and docs checks with pinned, checksum-verified tools; the same checks run on a workstation with make lint | [validate.yml](.github/workflows/validate.yml), [Makefile](Makefile), [green run on main](https://github.com/Karppimc/homelab-platform/actions/runs/50523866125), [#5](https://github.com/Karppimc/homelab-platform/pull/5), [#152](https://github.com/Karppimc/homelab-platform/pull/152) |
| Developer self-service | A golden path: a service template repo, a namespace baseline created from one small file, and a platform-owned service chart; tested end to end by onboarding a throwaway project | [namespace-baseline](platform/namespace-baseline), [service-chart](platform/service-chart), [New project](docs/new-project.md), [#26](https://github.com/Karppimc/homelab-platform/pull/26), [#31](https://github.com/Karppimc/homelab-platform/pull/31), [#151](https://github.com/Karppimc/homelab-platform/pull/151) |
| Security | No secrets in git (Ansible Vault, Secrets created in the cluster), least-privilege API tokens, HTTPS-only Ingress with a name-constrained local CA, a protected main branch | [ADR 0040](docs/adr/0040-secrets-are-created-in-the-cluster-never-committed.md), [ADR 0044](docs/adr/0044-ingress-certificates-come-from-a-local-ca.md), [ADR 0026](docs/adr/0026-the-main-branch-is-protected-for-everyone.md), [#50](https://github.com/Karppimc/homelab-platform/pull/50) |
| Documentation and decisions | Architecture decision records for every significant choice, a documentation site with onboarding pages and runbooks (built with --strict in CI), and a written report per course module | [Module 0](docs/modules/00-foundation.md), [docs/adr/](docs/adr/README.md), [site](https://karppimc.github.io/homelab-platform/), [#145](https://github.com/Karppimc/homelab-platform/pull/145) |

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
│   ├── alerts/           # PrometheusRules: Argo CD, Kyverno, Proxmox, backups, disks, certificates
│   ├── dashboards/       # Grafana dashboards as JSON: Proxmox hosts, k3s cluster, workloads, Kyverno policy reports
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

The `Makefile` is the entry point: `make up` brings the platform up (Terraform shows its plan and asks before applying, then the playbooks run in order), `make down` destroys the k3s VMs and nothing else, and `make lint` runs every check the CI workflow runs.

```text
$ make help
  help                   List the targets
  up                     Plan and apply Terraform (asks), then k3s, the bootstrap Secrets and Argo CD
  down                   Destroy the k3s VMs (never PBS or the Pi); asks before destroying
  lint                   Every check CI runs, in the same order
  lint-terraform         terraform fmt for root and modules, init without backend, validate
  lint-yaml              yamllint for the whole repository
  lint-ansible           ansible-lint with the pinned collections
  lint-manifests         kubeconform for the directories with Kubernetes manifests
  check-baseline         Render and validate the namespace baseline for every workload file
  check-service-chart    Render the service chart, schema negatives and policies
  test-policies          kyverno test for every policy
  check-alert-rules      promtool check and unit tests for platform/alerts
  check-alertmanager     amtool check of the config, the routes and the Discord messages
  check-chart-policies   Render every chart Argo CD deploys and apply the policies
  docs                   Build the documentation site with --strict
```

### From nothing in 12 minutes

![make up on an empty Proxmox cluster: Terraform creates three VMs, Ansible installs k3s and Argo CD, and every Argo CD application ends Synced and Healthy](docs/assets/make-up.gif)

Recorded on 2026-12-19 at 19:37 UTC, platform at commit [`e2ecfbb`](https://github.com/Karppimc/homelab-platform/commit/e2ecfbb) of `main`, after `make down` had destroyed the k3s VMs. `make up` from start to finish:

| Minute | Step |
|---|---|
| 0–4 | Terraform clones three VMs from the cloud-init template on two Proxmox nodes |
| 4–5 | `scripts/trust-k3s-host-keys.sh` checks each VM's SSH host key through the Proxmox guest agent |
| 5–6.5 | Ansible installs k3s on the control plane and joins both workers |
| 6.5–7.5 | Ansible creates the in-cluster Secrets and installs Argo CD, which takes over from Git |
| 7.5–12 | Argo CD deploys every platform component; all 15 applications Synced and Healthy |

The GIF plays at twice the speed with pauses over 1.5 s cut. The full recording is [docs/assets/make-up.cast](docs/assets/make-up.cast) (`asciinema play`), made with `scripts/record-make-up.sh`. The first attempts at this rebuild failed at five points that never show on a running cluster; they were fixed in [#156](https://github.com/Karppimc/homelab-platform/pull/156).

The steps below are what `make up` runs, one by one.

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

Grafana is published the same way at `https://grafana.home.arpa`. The platform's own dashboards are in the folder `Platform`: Proxmox hosts, k3s cluster, workloads and Kyverno policy reports. They come from [`platform/dashboards/`](platform/dashboards) and are read-only in the UI, so a rebuilt cluster has the same ones.

### TLS

The Ingresses get their certificates from cert-manager, signed by the platform's own CA. `bootstrap-secrets.yml` creates the CA once on the workstation (`~/.homelab-ca/`, outside the repository) and writes it into the cluster, so a rebuilt cluster keeps the same CA. The CA is name-constrained to `home.arpa`: a device that trusts it accepts its certificates for platform names only.

Trust the CA once per device: the steps are on the site's [Platform services](docs/platform-services.md#tls) page. A new Ingress gets a certificate with one annotation and a secret name:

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

The full path, from the template to a release, a rollback and removal, tested end to end, is on the site's [New project](docs/new-project.md) page. The reference below explains the two files.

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

**Check the room first, and the use afterwards.** The Grafana dashboard `Workloads: usage and quota` (folder `Platform`) shows how many more workloads of each quota size fit in the cluster's memory, and for every workload its owner, requests against the quota, usage against requests, pods and restarts. A new workload shows up there by itself.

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
| `platform/alerts/proxmox.yaml` | 7 | A Proxmox node is down or without quorum; a VM that should run is stopped; the backup datastore is over 80 % full |
| `platform/alerts/disks.yaml` | 5 | A disk of a Proxmox host reports that it is failing, has disappeared, has new bad sectors or is too hot |
| `platform/alerts/certificates.yaml` | 3 | A certificate cannot be issued or renewed, or has less than 14 days left |
| `platform/alerts/backup.yaml` | 3 | A k3s VM has no readable backup, or its newest one is over 26 hours old; Proxmox Backup Server does not answer |

Rules for the control-plane components that k3s runs inside one process (etcd, scheduler, controller manager, kube-proxy) are switched off: there is nothing to scrape, so they would only produce false alarms.

The platform's own rules are tested like the policies: `tests/alerts/` has `promtool` unit tests for each rule (it fires in the situation it is for and stays quiet otherwise), CI runs them, and a rule without a test fails the build. A wrong alert expression gives no error; the alert just never fires, so this is the only place such a mistake shows up.

**Where they go**

| Alerts | Receiver |
|---|---|
| `Watchdog` (always firing, proves the pipeline works) | Healthchecks.io, every 5 to 6 minutes |
| `InfoInhibitor`, everything with `severity: info` | Nowhere |
| Everything else, grouped by alert name and namespace, repeated every 12 hours while firing, with a message when resolved | Discord |

Before this, every alert went to a receiver called `null`: the rules fired and nobody heard them.

**When alerting itself stops**

Alerts cannot report that alerting is down. That happened in December 2026: the node that runs Prometheus was suspended for three days and nothing was sent. So `Watchdog` works as a dead man's switch: Alertmanager sends it to an external service, [Healthchecks.io](https://healthchecks.io), which mails the owner 20 minutes after the last ping. This covers a stopped Prometheus or Alertmanager, a lost node or cluster, and a power or internet outage. When messages to Discord fail, Alertmanager holds the ping back, so a dead channel is reported by mail too ([ADR 0054](docs/adr/0054-healthchecks-io-notices-when-alerting-stops.md)).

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

Every significant decision is an architecture decision record in [`docs/adr/`](docs/adr/README.md): the context, the options that were really considered, the decision and its consequences. A new decision gets its record in the pull request that makes it; a changed one gets a new record that supersedes the old.

**Infrastructure and Proxmox**

- [0001. Terraform provisions the Proxmox VMs](docs/adr/0001-terraform-provisions-the-proxmox-vms.md)
- [0002. Ansible installs k3s and bootstraps the cluster](docs/adr/0002-ansible-installs-k3s-and-bootstraps-the-cluster.md)
- [0004. Proxmox VE hosts the platform, not bare-metal k3s](docs/adr/0004-proxmox-ve-hosts-the-platform-not-bare-metal-k3s.md)
- [0005. VMs boot from cloud images configured by cloud-init](docs/adr/0005-vms-boot-from-cloud-images-configured-by-cloud-init.md)
- [0006. Proxmox storage is ext4 with LVM-thin, not ZFS](docs/adr/0006-proxmox-storage-is-ext4-with-lvm-thin-not-zfs.md)
- [0007. k3s is the Kubernetes distribution](docs/adr/0007-k3s-is-the-kubernetes-distribution.md)
- [0008. Ansible configures the Proxmox hosts too](docs/adr/0008-ansible-configures-the-proxmox-hosts-too.md)
- [0009. Every version is pinned](docs/adr/0009-every-version-is-pinned.md)
- [0010. Production stays on a separate host](docs/adr/0010-production-stays-on-a-separate-host.md)
- [0011. Two Proxmox nodes and a QDevice form the cluster](docs/adr/0011-two-proxmox-nodes-and-a-qdevice-form-the-cluster.md)
- [0012. The QDevice is installed by hand](docs/adr/0012-the-qdevice-is-installed-by-hand.md)
- [0013. The tie-breaker favours the node with the VMs](docs/adr/0013-the-tie-breaker-favours-the-node-with-the-vms.md)
- [0014. Segmentation offloads are off on the I219-LM NIC](docs/adr/0014-segmentation-offloads-are-off-on-the-i219-lm-nic.md)
- [0015. A VM's Proxmox node is one value and moving it migrates the VM](docs/adr/0015-a-vm-s-proxmox-node-is-one-value-and-moving-it-migrates-the.md)
- [0016. The k3s VMs use the CPU model x86-64-v3](docs/adr/0016-the-k3s-vms-use-the-cpu-model-x86-64-v3.md)
- [0017. An apply never reboots a node](docs/adr/0017-an-apply-never-reboots-a-node.md)
- [0018. Internal names use home.arpa](docs/adr/0018-internal-names-use-home-arpa.md)
- [0051. New k3s VMs' host keys are verified through the guest agent](docs/adr/0051-new-k3s-vms-host-keys-are-verified-through-the-guest-agent.md)

**GitOps, CI and policy**

- [0019. Ansible bootstraps Argo CD once, then Argo CD manages itself](docs/adr/0019-ansible-bootstraps-argo-cd-once-then-argo-cd-manages-itself.md)
- [0020. One root Application deploys every platform component](docs/adr/0020-one-root-application-deploys-every-platform-component.md)
- [0021. Argo CD runs as a lean install](docs/adr/0021-argo-cd-runs-as-a-lean-install.md)
- [0022. New policies run in Audit before they deny](docs/adr/0022-new-policies-run-in-audit-before-they-deny.md)
- [0023. Policies are tested like code](docs/adr/0023-policies-are-tested-like-code.md)
- [0024. Charts are checked against the policies before they merge](docs/adr/0024-charts-are-checked-against-the-policies-before-they-merge.md)
- [0025. One CI check gates the main branch](docs/adr/0025-one-ci-check-gates-the-main-branch.md)
- [0026. The main branch is protected for everyone](docs/adr/0026-the-main-branch-is-protected-for-everyone.md)
- [0027. Workloads must carry the standard labels](docs/adr/0027-workloads-must-carry-the-standard-labels.md)
- [0028. Policy exceptions are narrow and live in one namespace](docs/adr/0028-policy-exceptions-are-narrow-and-live-in-one-namespace.md)
- [0029. Admission fails closed](docs/adr/0029-admission-fails-closed.md)
- [0030. Policies are CEL ValidatingPolicies](docs/adr/0030-policies-are-cel-validatingpolicies.md)
- [0052. Ansible collections are installed from GitHub pinned by commit, not from Galaxy](docs/adr/0052-ansible-collections-are-installed-from-github-pinned-by-comm.md)

**What the platform offers to teams**

- [0031. A namespace baseline is the landing zone of a workload](docs/adr/0031-a-namespace-baseline-is-the-landing-zone-of-a-workload.md)
- [0032. Metrics and health endpoints stay off the Ingress](docs/adr/0032-metrics-and-health-endpoints-stay-off-the-ingress.md)
- [0033. Services are published over HTTPS only](docs/adr/0033-services-are-published-over-https-only.md)
- [0034. The platform owns the service chart](docs/adr/0034-the-platform-owns-the-service-chart.md)
- [0035. The template and each service live in their own repositories](docs/adr/0035-the-template-and-each-service-live-in-their-own-repositories.md)
- [0036. An image tag is the commit SHA and a release is a pull request](docs/adr/0036-an-image-tag-is-the-commit-sha-and-a-release-is-a-pull-reque.md)
- [0037. The baseline sets no CPU limits](docs/adr/0037-the-baseline-sets-no-cpu-limits.md)
- [0038. The control plane is tainted](docs/adr/0038-the-control-plane-is-tainted.md)
- [0039. Prometheus discovers ServiceMonitors in every namespace](docs/adr/0039-prometheus-discovers-servicemonitors-in-every-namespace.md)
- [0040. Secrets are created in the cluster, never committed](docs/adr/0040-secrets-are-created-in-the-cluster-never-committed.md)

**Observability and alerting**

- [0041. Metrics use kube-prometheus-stack](docs/adr/0041-metrics-use-kube-prometheus-stack.md)
- [0042. Loki runs in single-binary mode on the filesystem](docs/adr/0042-loki-runs-in-single-binary-mode-on-the-filesystem.md)
- [0043. Logs carry few, stable labels](docs/adr/0043-logs-carry-few-stable-labels.md)
- [0044. Ingress certificates come from a local CA](docs/adr/0044-ingress-certificates-come-from-a-local-ca.md)
- [0045. Alerts go to one Discord channel](docs/adr/0045-alerts-go-to-one-discord-channel.md)
- [0053. natrontech/pbs-exporter reports the PBS backups to Prometheus](docs/adr/0053-natrontech-pbs-exporter-reports-the-pbs-backups-to-prometheu.md)
- [0054. Healthchecks.io notices when alerting stops](docs/adr/0054-healthchecks-io-notices-when-alerting-stops.md)
- [0055. Grafana dashboards are plain JSON in git](docs/adr/0055-grafana-dashboards-are-plain-json-in-git.md)

**Backups and recovery**

- [0046. Proxmox Backup Server backs up the VMs](docs/adr/0046-proxmox-backup-server-backs-up-the-vms.md)
- [0047. Recovery is planned with a recovery matrix](docs/adr/0047-recovery-is-planned-with-a-recovery-matrix.md)
- [0048. The backup client cannot delete backups](docs/adr/0048-the-backup-client-cannot-delete-backups.md)
- [0049. The backup disk is a virtual disk on the HDD](docs/adr/0049-the-backup-disk-is-a-virtual-disk-on-the-hdd.md)

**Documentation**

- [0050. The documentation is a MkDocs site on GitHub Pages](docs/adr/0050-the-documentation-is-a-mkdocs-site-on-github-pages.md)

**Repository**

- [0003. The repository layout is kept as it grew](docs/adr/0003-the-repository-layout-is-kept-as-it-grew.md)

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
