# 0026. The main branch is protected for everyone

- Status: Accepted
- Date: 2026-11-13

## Context

Argo CD deploys whatever lands on `main`, so a commit to `main` is a deployment. The repository has one owner, who could push past review.

## Options considered

- **A ruleset with no bypass actors**: changes only through a pull request with a green `validate` check and resolved conversations, squash-merged; no direct or force pushes, the owner included. Approvals are 0 because the owner's merge is the approval. Chosen.
- **Protection with an owner bypass**: convenient, but the cluster could run unvalidated commits.

Other options were not recorded when the decision was made.

## Decision

`main` is protected by the ruleset `golden-path: main` without bypass; every change is a squash-merged pull request with a green `validate` check.

## Consequences

- The cluster only ever runs validated commits.
- A broken CI blocks every change: break glass is disabling the ruleset in the repository settings, fixing, and re-enabling it.

## Sources

- [#6](https://github.com/Karppimc/homelab-platform/issues/6), [#8](https://github.com/Karppimc/homelab-platform/pull/8)
