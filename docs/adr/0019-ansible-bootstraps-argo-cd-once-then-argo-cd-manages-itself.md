# 0019. Ansible bootstraps Argo CD once, then Argo CD manages itself

- Status: Accepted
- Date: 2026-10-24

## Context

Everything in `platform/` is deployed by Argo CD, but Argo CD cannot install itself on an empty cluster. Something has to do the first install and hand over.

## Options considered

- **Ansible does the first Helm install** (`playbooks/argocd.yml`) and applies the root Application; from then on an Application in `platform/apps/argocd.yaml` manages Argo CD's own chart. Chosen: Ansible already runs the cluster bootstrap (ADR 0002).
- **Keep installing and upgrading Argo CD from Ansible**: two tools would own the same component.

Other options were not recorded when the decision was made.

## Decision

Ansible installs Argo CD only on a fresh cluster; afterwards Argo CD upgrades itself from the version pinned in `platform/apps/argocd.yaml`.

## Consequences

- One owner per component after the bootstrap; an Argo CD upgrade is a reviewed change in Git.
- The chart version in the playbook is only for bootstrapping and can lag behind; CLAUDE.md says so.
- A broken Argo CD self-upgrade needs the break-glass path (the playbook or a manual Helm command).

## Sources

- [`feat(gitops): bootstrap Argo CD with Ansible and Helm`](https://github.com/Karppimc/homelab-platform/commit/c28d016) (2026-10-24)
- [`feat(gitops): add app-of-apps root and Argo CD self-management`](https://github.com/Karppimc/homelab-platform/commit/a69a515)
