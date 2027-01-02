# Platform services

What every workload on the platform gets, and how to use it. The [charter](charter.md) says who owns what; this page is the practical side.

## Namespace and quota

A workload file `platform/workloads/<name>.yaml` gives a namespace with guardrails ([ADR 0031](adr/0031-a-namespace-baseline-is-the-landing-zone-of-a-workload.md)):

| Quota size | CPU requests | Memory requests | Memory limits | Pods |
|---|---|---|---|---|
| `small` | 500m | 512Mi | 1Gi | 10 |
| `medium` | 1 | 1Gi | 2Gi | 20 |
| `large` | 2 | 2Gi | 4Gi | 40 |

A LimitRange fills in requests and a memory limit for containers that set none. There are no CPU limits ([ADR 0037](adr/0037-the-baseline-sets-no-cpu-limits.md)).

## Network

Network policies deny everything by default. Allowed: DNS, traffic inside the namespace, ingress from Traefik and from Prometheus. A workload that calls anything outside its namespace adds its own NetworkPolicy.

## Policies

Every pod must pass four policies at admission ([ADR 0029](adr/0029-admission-fails-closed.md)):

- a memory request and limit on every container
- a pinned image tag, never `latest`
- `runAsNonRoot: true`, with a numeric `runAsUser` when the image names its user
- the labels `app.kubernetes.io/name`, `part-of` and `managed-by`

The service chart sets all of these, so a service deployed with it passes by construction ([ADR 0034](adr/0034-the-platform-owns-the-service-chart.md)).

## Metrics and dashboards

The service chart adds a ServiceMonitor for `/metrics`; Prometheus picks it up from any namespace ([ADR 0039](adr/0039-prometheus-discovers-servicemonitors-in-every-namespace.md)). Dashboards are in Grafana at `https://grafana.home.arpa`. The folder `Platform` has the platform's own (Proxmox hosts, k3s cluster, workloads, Kyverno policy reports); they are JSON files in `platform/dashboards/` and change through a pull request ([ADR 0055](adr/0055-grafana-dashboards-are-plain-json-in-git.md)).

`Workloads: usage and quota` is the one for a team: what its workload requests and uses, and how much of its quota is left.

## Logs

Every pod's logs go to Loki. In Grafana, Explore, data source Loki:

```logql
{namespace="<your namespace>"} |= "error"
```

The labels are `namespace`, `pod`, `container`, `node` and `app`; everything else is in the log line ([ADR 0043](adr/0043-logs-carry-few-stable-labels.md)). Logs and metrics are kept for 7 days.

## Alerts

Platform alerts (pods crash-looping, a node not ready, a disk filling up, an Argo CD application degraded, a policy denying a request) go to one Discord channel with a message that says what broke, where and since when ([ADR 0045](adr/0045-alerts-go-to-one-discord-channel.md)). If alerting itself stops, an external service mails the platform owner ([ADR 0054](adr/0054-healthchecks-io-notices-when-alerting-stops.md)). Alerts about a service's own behaviour are planned as part of the service chart ([#37](https://github.com/Karppimc/homelab-platform/issues/37)).

## TLS

A service published with the chart gets an HTTPS-only Ingress with a certificate for its `*.home.arpa` host, signed by the platform's CA and renewed by cert-manager ([ADR 0044](adr/0044-ingress-certificates-come-from-a-local-ca.md)).

Trust the CA once per device. On Windows, copy `ca.crt` from `~/.homelab-ca/` in WSL to the Downloads folder, then in PowerShell (current user's store, no administrator rights):

```powershell
certutil -user -addstore Root "$env:USERPROFILE\Downloads\homelab-ca.crt"
```

Chrome and Edge use the Windows store; Firefox has its own. Names under `home.arpa` resolve through the hosts file until LAN DNS exists ([#34](https://github.com/Karppimc/homelab-platform/issues/34)).

## Backups

The VMs that run the cluster are backed up every night to Proxmox Backup Server, so a workload's volumes are included. A restore brings back a whole VM, not one namespace; a workload that needs finer restores keeps its own backups ([Recovery](recovery.md)).
