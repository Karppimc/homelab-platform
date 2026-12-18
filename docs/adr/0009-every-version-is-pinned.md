# 0009. Every version is pinned

- Status: Accepted
- Date: 2026-10-21

## Context

A rebuild should produce the platform that was tested, not whatever is newest that day. Floating versions (`latest`, version ranges without an upper bound) make a rebuild a silent upgrade.

## Options considered

- **Pin everything**: Terraform providers, k3s, Helm charts, container images, CI tools (by SHA256) and GitHub Actions (by commit). Chosen.
- **Track the newest versions**: no update work, but no reproducible rebuild.

Other options were not recorded when the decision was made.

## Decision

All versions are pinned; a Kyverno policy rejects image tags `latest`, and CI pins its tools and actions in one `env` block.

## Consequences

- A rebuild is reproducible, and every upgrade is a reviewed change.
- Upgrades are manual work until automated update pull requests exist (Renovate is planned).

## Sources

- README, "Design decisions", added in [`docs: update README for phase 2`](https://github.com/Karppimc/homelab-platform/commit/f466496) (2026-10-21)
