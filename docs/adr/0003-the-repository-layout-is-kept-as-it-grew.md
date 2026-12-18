# 0003. The repository layout is kept as it grew

- Status: Accepted
- Date: 2026-12-14

## Context

A course plan for the portfolio suggested restructuring the repository into `terraform/`, `ansible/`, `clusters/`, `apps/` and `docs/`. The repository already had a layout that grew with the platform: `infra/terraform/` (root configuration and modules), `ansible/`, `platform/` (everything Argo CD deploys), `tests/`, `scripts/` and `docs/`. The paths are referenced from the CI workflow, the Argo CD Applications (which read `platform/` from `main`), the check scripts and the documentation.

## Options considered

- **Restructure** to `terraform/ clusters/ apps/`: matches the course plan, but moving `platform/` changes the paths that every Argo CD Application reads from `main`, so a rename is a migration of the running cluster, plus changes to CI, scripts and docs, for no change in what the platform does.
- **Keep the current layout** and document it: CLAUDE.md already describes every directory, and `platform/` already plays the role of `clusters/` and `apps/` together. Chosen.

## Decision

The repository layout stays as it is (`infra/terraform`, `ansible`, `platform`, `tests`, `scripts`, `docs`). New content goes into the existing directories, and the layout is described in CLAUDE.md, "Repository layout".

## Consequences

- No migration of Argo CD paths and no churn in CI, scripts and docs.
- The names differ from the course plan and from some common GitOps examples; the "Repository layout" section and this record explain where things are.
- Revisit if the platform grows a second cluster or a cloud part that needs `clusters/<name>/` (the location of the cloud work is still open).

## Sources

- [#18](https://github.com/Karppimc/homelab-platform/issues/18), criterion "ADR 0003: repository layout"
- The owner's decision on 2026-12-14, when the course plan was reviewed against the repository
- CLAUDE.md, "Repository layout"
