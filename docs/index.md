# Start here

Homelab Platform is a self-hosted **internal developer platform** on repurposed hardware: a two-node Proxmox VE cluster, a three-node k3s cluster on top of it, and the tooling that lets a team ship a service through a paved road, with GitOps, policies, monitoring, TLS and backups provided by the platform.

## What lives where

| Repository | What it is | Who uses it |
|---|---|---|
| [homelab-platform](https://github.com/Karppimc/homelab-platform) | The platform: Proxmox VMs (Terraform), host and cluster configuration (Ansible), everything Argo CD deploys (`platform/`), the namespace baseline, the service chart and the policies | The platform team |
| [golden-path](https://github.com/Karppimc/golden-path) | A Claude Code plugin with the workflow, coding standards and skills every repository follows | Everyone |
| [service-template](https://github.com/Karppimc/service-template) | A GitHub template for a new service: Go code, Dockerfile, CI with image scanning | A team starting a service |
| [reference-service](https://github.com/Karppimc/reference-service) | A service created from the template and running on the platform | A team looking for a working example |

## How this site is organised

- **Platform charter**: what the platform provides and what a workload team owns
- **New engineer** and **New project**: step-by-step paths onto the platform
- **Golden path** and **Platform services**: how work is done here and what the platform gives a workload
- **Runbooks**: procedures for when something breaks
- **Decisions**: one record per architecture decision, with the options that were considered
- **Portfolio**: the skills this project demonstrates and the evidence for each

The pages are Markdown in [`docs/`](https://github.com/Karppimc/homelab-platform/blob/main/docs) and change through pull requests like the code.
