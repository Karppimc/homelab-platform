# 0012. The QDevice is installed by hand

- Status: Accepted
- Date: 2026-12-05

## Context

The QDevice runs on the Raspberry Pi, which hosts the production website and is out of the platform's scope. `pvecm qdevice setup` needs root SSH from a cluster node to the Pi.

## Options considered

- **Install `corosync-qnetd` by hand** and grant root SSH with a key limited to one source IP (`from=`), removed right after the setup. Chosen.
- **Automate the Pi with Ansible** from this repository: repeatable, but puts production under the platform's automation, against the separate-host decision.

## Decision

The Pi's only change is the Debian package `corosync-qnetd`; a re-setup uses the temporary, IP-limited root key described in CLAUDE.md.

## Consequences

- The production host stays outside the platform's automation.
- A re-setup is a manual, documented procedure.

## Sources

- [#58](https://github.com/Karppimc/homelab-platform/issues/58), [#60](https://github.com/Karppimc/homelab-platform/pull/60)
