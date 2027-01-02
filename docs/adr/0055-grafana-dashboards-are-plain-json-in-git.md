# 0055. Grafana dashboards are plain JSON in git

- Status: Accepted
- Date: 2027-01-02

## Context

Grafana has no persistent volume, so a dashboard made in the UI is lost when the pod or the cluster is rebuilt. Until now only the dashboards that come with the charts existed in code. The platform needs its own for the Proxmox hosts, the k3s cluster and the policy reports, and more will follow (quotas in [#38](https://github.com/Karppimc/homelab-platform/issues/38), the SLO in [#94](https://github.com/Karppimc/homelab-platform/issues/94)). Every change has to go through a pull request and Argo CD, and the cluster has little memory to spare for another controller.

## Options considered

- **Plain JSON, one file per dashboard** (chosen): Grafana's own format. Kustomize makes ConfigMaps of the files, and the sidecar that already runs in the Grafana pod loads them. Nothing new to install.
- **Grafonnet** (dashboards generated from Jsonnet): less repetition and smaller diffs, but a language and a build step for a handful of dashboards, and the generated JSON still has to be delivered the same way.
- **Grafana Operator**: dashboards, folders and data sources as custom resources, but one more controller and its CRDs to run and upgrade, for something the sidecar already does.

## Decision

Dashboards are JSON files in `platform/dashboards/`. Kustomize turns them into ConfigMaps, Argo CD deploys them and Grafana's sidecar loads them into the folder `Platform`. They are read-only in the UI.

## Consequences

- A rebuilt cluster gets the same dashboards, and a change is reviewed like any other.
- A dashboard can be tried out in the UI and exported, because the file is what Grafana itself reads and writes.
- JSON diffs are long and hard to review. `scripts/check-dashboards.py` catches what a reader misses (data source, query syntax, a file that is never deployed), but not a panel whose query returns nothing.
- Repeated panels are copied, not shared. Revisit Grafonnet when the same panels have to be kept alike in many dashboards.

## Sources

- [#97](https://github.com/Karppimc/homelab-platform/issues/97) and its [plan](https://github.com/Karppimc/homelab-platform/issues/97#issuecomment-8314865797)
