# 0045. Alerts go to one Discord channel

- Status: Accepted
- Date: 2026-11-15

## Context

An alert that nobody receives is not monitoring. The platform has one person on call.

## Options considered

- **Alertmanager routes everything above `info` to one Discord channel**, with the webhook URL from Ansible Vault through a mounted Secret. One channel on purpose: routing by team would only add places to forget to look. Chosen.
- **Routing per team or severity to several channels**: useful with several teams, noise here.

Other options were not recorded when the decision was made.

## Decision

All alerts except `Watchdog`, `InfoInhibitor` and `severity: info` go to one Discord channel; the messages come from tested templates.

## Consequences

- Every alert reaches the owner.
- Nothing checks that the channel still works, and alerting stops entirely when Prometheus or Alertmanager is down: an external dead man's switch is planned ({i(140)}).
- Proxmox and PBS post their own notifications to the same channel.

## Sources

- [#14](https://github.com/Karppimc/homelab-platform/issues/14), [#43](https://github.com/Karppimc/homelab-platform/pull/43)
