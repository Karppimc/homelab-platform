# Golden path

The golden path is how work is done in every repository of the platform: the same steps, the same checks and the same standards, packaged as the [golden-path](https://github.com/Karppimc/golden-path) plugin for Claude Code. It applies to the platform team and to workload teams alike.

## The workflow

```
issue → branch → change → review skill → pull request → squash merge → cleanup
```

| Step | Rule | Plugin skill |
|---|---|---|
| Issue | Every change starts from an issue on the board, with acceptance criteria and a label | `pick-issue`, `plan-feature` for larger work |
| Branch | `feature/<issue>-<slug>` or `fix/<issue>-<slug>` from an up-to-date `main`, never a direct push | `pick-issue` |
| Review | The review skill for the language runs before the pull request; blocking findings are fixed first | `review-terraform`, `review-ansible`, `review-kubernetes` |
| Pull request | Links its issue (`Closes #n`), lists what was tested, and records changes made outside Git | `create-pr` |
| Merge | Squash merge after a green `validate` check; in a repository with one owner the owner's merge is the approval | (the owner) |
| Cleanup | The branch is deleted, the card moves to Done | `cleanup-merged-branch` |

A larger issue can ship in parts: earlier pull requests say `Part k of m of #n` and `Refs #n`, and only the last one closes the issue.

## Standards

The plugin's coding standards cover Terraform, Ansible and Kubernetes: pinned versions, idempotent infrastructure, least privilege, no secrets in Git, tests for policies and alerts. A choice between real alternatives gets an [architecture decision record](adr/README.md) in the pull request that makes it.

## Guardrails in the tooling

- A **safety hook** asks before commands that change live infrastructure: `terraform apply`, `ansible-playbook` without `--check`, `kubectl apply/delete/drain`, Proxmox `qm` and `pvesh` changes.
- A **secret guard hook** stops commands that would print a secret (an Ansible Vault, a Kubernetes Secret, a private key); `vault-key-check.sh` checks a vault key's shape without showing it.
- The **`validate` workflow** runs the same checks on every pull request, and `main` accepts nothing without it.
