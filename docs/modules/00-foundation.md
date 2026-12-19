# Module 0: Foundation

Module 0 turns a working homelab into a project someone else can read, check and rebuild: one command to bring it up, the reasons behind it written down, and a site that explains it. It ran from 2026-12-14 to 2026-12-19.

## What was built

| Area | Result | Issue | Pull requests |
|---|---|---|---|
| Ownership | A [platform charter](../charter.md): what the platform provides, what a workload team owns, how a workload comes onto the platform | [#16](https://github.com/Karppimc/homelab-platform/issues/16) | [#146](https://github.com/Karppimc/homelab-platform/pull/146) |
| Decisions | 51 [architecture decision records](../adr/README.md), grouped by area in the README; the earlier "Design decisions" prose became an index | [#18](https://github.com/Karppimc/homelab-platform/issues/18) | [#137](https://github.com/Karppimc/homelab-platform/pull/137), [#138](https://github.com/Karppimc/homelab-platform/pull/138), [#142](https://github.com/Karppimc/homelab-platform/pull/142), [#143](https://github.com/Karppimc/homelab-platform/pull/143), [#144](https://github.com/Karppimc/homelab-platform/pull/144) |
| Work items | An issue template for course tasks (goal, acceptance criteria, evidence), milestones M00–M10 and module labels | [#80](https://github.com/Karppimc/homelab-platform/issues/80) | [#81](https://github.com/Karppimc/homelab-platform/pull/81) |
| Documentation site | MkDocs Material on GitHub Pages, built with `--strict` in CI | [#134](https://github.com/Karppimc/homelab-platform/issues/134) | [#145](https://github.com/Karppimc/homelab-platform/pull/145) |
| Onboarding | [New engineer](../new-engineer.md), [Golden path](../golden-path.md), [Platform services](../platform-services.md) and [New project](../new-project.md), the last one written from an end-to-end onboarding of a throwaway project | [#135](https://github.com/Karppimc/homelab-platform/issues/135) | [#147](https://github.com/Karppimc/homelab-platform/pull/147), [#150](https://github.com/Karppimc/homelab-platform/pull/150), [#151](https://github.com/Karppimc/homelab-platform/pull/151) |
| One command | A `Makefile`: `make up`, `make down`, `make lint` and one target per CI check; the `validate` workflow calls the same targets | [#84](https://github.com/Karppimc/homelab-platform/issues/84) | [#152](https://github.com/Karppimc/homelab-platform/pull/152) |
| From nothing | `make up` on an empty cluster, fixed at five points and recorded | [#154](https://github.com/Karppimc/homelab-platform/issues/154) | [#156](https://github.com/Karppimc/homelab-platform/pull/156) |
| Evidence | A skills table (job requirement, evidence, links) in the README and on the [Portfolio](../portfolio.md) page, and the recording of `make up` | [#87](https://github.com/Karppimc/homelab-platform/issues/87) | [#153](https://github.com/Karppimc/homelab-platform/pull/153), [#157](https://github.com/Karppimc/homelab-platform/pull/157) |

## How to test it

Every check CI runs, on a workstation set up as on [New engineer](../new-engineer.md):

```bash
make lint      # terraform, yamllint, ansible-lint, kubeconform, baseline, service chart,
               # kyverno test, promtool, amtool, chart policies, mkdocs --strict
```

The platform from nothing (destroys the k3s VMs; PBS and the Raspberry Pi are never touched):

```bash
make down      # asks "destroy k3s", then Terraform asks
make up        # Terraform asks once; about 12 minutes
kubectl get nodes                       # three nodes Ready
kubectl -n argocd get applications      # every application Synced and Healthy
```

After a rebuild the Grafana and Argo CD admin passwords are new (read them from the Secrets `grafana-admin` and `argocd-initial-admin-secret`), and the new `terraform.tfstate` goes to the password manager again.

The [recording](https://github.com/Karppimc/homelab-platform#from-nothing-in-12-minutes) shows the run of 2026-12-19 at commit `e2ecfbb`: Terraform 4 minutes, host keys 1, k3s 1.5, Secrets and Argo CD 1, then 4.5 minutes until all 15 applications were healthy.

The decision records: `docs/adr/README.md` is the index, and every record links its issue or pull request.

## What was learned

- **A rebuild is a test that a running cluster cannot replace.** `make up` had passed every check, yet the first run on an empty cluster failed at five points: changed SSH host keys, the apt lock during cloud-init, a directory the playbook assumed, Argo CD applications waiting for each other's CRDs, and Terraform deleting the backup job on destroy ([#154](https://github.com/Karppimc/homelab-platform/issues/154)). Each was invisible because the cluster had only ever been changed in place. A full rebuild belongs after any change to the bootstrap path.
- **Provider defaults can remove a safety net quietly.** bpg's `purge_on_destroy` defaults to true: destroying the VMs took them out of the backup job, and Proxmox deleted the empty job. Nothing failed; the next backup would simply not have happened. The module now sets it to false, and the job was recreated by hand.
- **Records written after the fact must stay honest.** Several first drafts of the decision records listed alternatives nobody had weighed; they were taken out. A record with one real option is better than one with invented ones.
- **Following your own onboarding path finds what reviews miss.** Onboarding a throwaway project end to end found a check script that assumed the service was called `example` ([#148](https://github.com/Karppimc/homelab-platform/issues/148)) and Go vulnerabilities in the service template.
- **One place for the checks keeps local and CI equal.** With CI calling `make` targets, a check that passes on the workstation passes in CI. Making `lint-ansible` work locally also fixed a long-standing gap: a pipx ansible-lint could not see the `kubernetes.core` collection.
- **Host keys can be checked without a person.** The rebuilt VMs' keys are read through the Proxmox guest agent and compared with what the VM presents ([ADR 0051](../adr/0051-new-k3s-vms-host-keys-are-verified-through-the-guest-agent.md)), instead of turning host key checking off.

## Open after this module

- [#155](https://github.com/Karppimc/homelab-platform/issues/155): the backup groups of the control plane and the template are missing from PBS, although vzdump reported both backups as successful
- [#140](https://github.com/Karppimc/homelab-platform/issues/140): nothing outside the cluster notices when the whole cluster is down
- The "k3s VMs to PBS" backup job exists only in Proxmox's configuration, not in code
