# 0036. An image tag is the commit SHA and a release is a pull request

- Status: Accepted
- Date: 2026-11-15

## Context

A service needs a release process that is traceable and can be rolled back. Mutable tags (`latest`, a reused version) make it unclear what runs.

## Options considered

- **CI pushes one image per commit on `main`, tagged with the commit SHA, and never overwrites a tag**; deploying is a reviewed change of `image.tag` in the service's `deploy/values.yaml`, which Argo CD picks up. Chosen.

Other options were not recorded when the decision was made.

## Decision

A release is a pull request that changes `image.tag` to a commit SHA; a rollback is a revert.

## Consequences

- Every running image maps to one commit, and every release is reviewed.
- SHAs are not readable for people; the pull request carries the description.

## Sources

- [#17](https://github.com/Karppimc/homelab-platform/issues/17), [#32](https://github.com/Karppimc/homelab-platform/pull/32)
