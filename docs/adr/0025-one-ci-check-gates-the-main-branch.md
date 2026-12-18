# 0025. One CI check gates the main branch

- Status: Accepted
- Date: 2026-11-13

## Context

CI checks several stacks (Terraform, Ansible, YAML, Kubernetes) as separate jobs. Branch protection names the checks it requires, so every job rename or new job would mean changing the ruleset too.

## Options considered

- **One aggregate job**: a final `validate` job that passes only when every other job passed; the ruleset requires only that name. Chosen.
- **Require every job by name**: the ruleset changes whenever the jobs do.

Other options were not recorded when the decision was made.

## Decision

The `validate` workflow ends in a `validate` job that passes only if all jobs passed, and the ruleset requires that one check. No job needs credentials or network access to the homelab.

## Consequences

- Jobs can be added or renamed without touching the ruleset.
- The aggregate job must use `if: always()`, or a failed dependency would skip it and a skipped required check counts as passed.
- Nothing in CI can reach the cluster: anything that needs it (a `terraform plan`, a live check) happens on the workstation.

## Sources

- [#2](https://github.com/Karppimc/homelab-platform/issues/2), [#5](https://github.com/Karppimc/homelab-platform/pull/5)
