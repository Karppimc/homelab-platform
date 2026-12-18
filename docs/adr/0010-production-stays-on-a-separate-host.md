# 0010. Production stays on a separate host

- Status: Accepted
- Date: 2026-10-19

## Context

The production website runs on a Raspberry Pi. The homelab platform is where experiments happen, and experiments break things.

## Options considered

- **Keep production on its own host**, outside the platform's automation. Chosen.
- **Run production on the platform**: one environment to run, but a broken experiment could take the site down.

Other options were not recorded when the decision was made.

## Decision

The production site stays on the Raspberry Pi and nothing in this repository automates it. Its only role in the platform is the QDevice (a separate record).

## Consequences

- An experiment cannot take down the live site.
- The site gets none of the platform's features (GitOps, monitoring, backups).
- Revisit when the platform has proven itself: the owner has suggested bringing the site in later as a prototype tenant, starting with a staging copy.

## Sources

- README, "Design decisions", added in [`README added`](https://github.com/Karppimc/homelab-platform/commit/df6462f) (2026-10-19)
