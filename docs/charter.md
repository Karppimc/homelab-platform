# Platform charter

## Mission

The platform team runs a platform that lets a team ship and operate a service **without manual work from the platform team**: the team brings its code, the platform brings the environment, the guardrails and the tooling. The platform team owns the platform, not the workloads on it.

## Principles

- **Self-service.** A team gets an environment from one small file in a pull request, and releases by changing its own values file. Nobody files a ticket and waits.
- **You build it, you run it.** A team owns its service from code to production: the image, the configuration, the alerts about its own behaviour and the answer when it breaks.
- **Governance through automation.** Rules are policies and checks that run on every change (Kyverno at admission, CI on every pull request), not manual reviews by the platform team.
- **Everything as code.** The platform and every workload on it are described in Git; Argo CD applies `main`, and a change that is not in Git does not last.
- **Own hardware.** The platform runs on repurposed machines in a home lab. The production website stays on its own host, outside the platform ([ADR 0010](adr/0010-production-stays-on-a-separate-host.md)).

## What the platform provides

| Area | What a workload gets | Where it is defined |
|---|---|---|
| Compute | A three-node k3s cluster on a two-node Proxmox VE cluster, with live migration between the hosts | `infra/terraform`, `ansible` |
| GitOps | Argo CD deploys what is on `main`; a workload's Applications deploy only from its own repositories and into its own namespace | `platform/apps`, the AppProject in the baseline |
| Landing zone | A namespace with a resource quota, default limits, default-deny network policies and a scoped Argo CD project, from one workload file | `platform/namespace-baseline`, `platform/workloads` |
| Deployment | A service chart that renders a Deployment, Service, ServiceMonitor and an optional HTTPS Ingress that pass every policy | `platform/service-chart` |
| Starting point | A service template with code, Dockerfile and CI with image scanning, and a running reference service | [service-template](https://github.com/Karppimc/service-template), [reference-service](https://github.com/Karppimc/reference-service) |
| Guardrails | Policies that deny containers without memory limits, `latest` image tags, containers running as root and workloads without the standard labels | `platform/policies` |
| Observability | Metrics scraped from any ServiceMonitor, logs from every pod in Loki, dashboards in Grafana, platform alerts in Discord | `platform/monitoring`, `platform/dashboards`, `platform/alerts` |
| TLS | Certificates for `*.home.arpa` from the platform's CA, renewed by cert-manager | `platform/cert-manager-issuers` |
| Backups | Nightly backups of the cluster's VMs, which include every namespace's volumes; a tested control-plane restore | [Recovery](recovery.md) |
| Workflow | The golden-path plugin: issues, branches, reviews and pull requests the same way in every repository | [golden-path](https://github.com/Karppimc/golden-path) |

## What a workload team owns

| Area | What the team owns |
|---|---|
| Code and image | Its repository, its CI, the image it builds and what is inside the image |
| Configuration | `deploy/values.yaml` in its repository: the image tag (a release), ports, resource requests and limits, the Ingress host |
| Capacity | Its requests within the quota size it asked for; a larger quota is a change to its workload file |
| Behaviour | Alerts about its own service (today the platform's generic alerts apply; workload-owned alerts are planned in [#37](https://github.com/Karppimc/homelab-platform/issues/37)) |
| Data | What its service stores and whether a VM-level restore is enough for it |
| Outbound access | A NetworkPolicy of its own for anything it calls outside its namespace, since the baseline allows only DNS out |
| Incidents | Its service's incidents; the platform team handles incidents of the platform itself |

## Where the line is, by example

- **reference-service** is a workload: its code, image and values live in [Karppimc/reference-service](https://github.com/Karppimc/reference-service); the platform provides its namespace (`platform/workloads/reference.yaml`), the chart and the guardrails.
- **The podinfo demo** (`demo` namespace) is a workload too, deployed from a third-party chart through the same baseline. It is not part of the platform; it is planned to be replaced by reference-service ([#42](https://github.com/Karppimc/homelab-platform/issues/42)).
- **Argo CD, Kyverno, the monitoring stack and cert-manager** are the platform. Teams use them, but never change them in their own repositories.

## How a workload comes onto the platform

1. Create the service from the [service template](https://github.com/Karppimc/service-template) (or bring an existing image).
2. Open a pull request here with `platform/workloads/<name>.yaml` (name, owner, quota size, source repositories): the namespace and its guardrails follow.
3. In the same pull request, add `platform/apps/<name>.yaml`: the platform's service chart with `deploy/values.yaml` from the service's repository.
4. Release by changing `image.tag` in `deploy/values.yaml`; roll back by reverting that change.

The step-by-step path, with every command, is on the [New project](new-project.md) page.
