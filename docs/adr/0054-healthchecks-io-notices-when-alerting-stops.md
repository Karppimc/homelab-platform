# 0054. Healthchecks.io notices when alerting stops

- Status: Accepted
- Date: 2027-01-02

## Context

On 2026-12-15 `pve2` was suspended for three days and took `k3s-worker-2` with it. Prometheus and Alertmanager run on that node, so nothing alerted ([#140](https://github.com/Karppimc/homelab-platform/issues/140)). A deleted Discord webhook would be just as silent: the alert about failed notifications goes to the same channel ([ADR 0045](0045-alerts-go-to-one-discord-channel.md)). Alerting cannot report its own absence.

## Options considered

- **Healthchecks.io, pinged by Alertmanager** (chosen): `Watchdog`, an alert that always fires, is sent to an external check about every 5 minutes, and a missing ping is reported by mail. It covers Prometheus, Alertmanager, the cluster, the power and the internet connection. The free plan has 20 checks.
- **Dead Man's Snitch**: the same idea, but the free plan has only one check.
- **Moving or replicating Prometheus**: survives the loss of one node, but not of the cluster, the power or the internet connection, and alerting would still watch itself.

## Decision

Alertmanager pings a Healthchecks.io check with `Watchdog`, and the check mails the owner 20 minutes after the last ping (period 10 minutes, grace 10 minutes). Failed Discord notifications hold the ping back, so a dead channel is reported the same way.

## Consequences

- An outage of the alerting, or of everything, is noticed in about half an hour instead of days. Mail does not depend on Discord.
- A short node reboot stays quiet. Planned downtime longer than about 20 minutes sends a mail unless the check is paused first.
- A dead Discord channel is noticed only when a notification fails, so not before the first alert after it broke.
- The platform depends on an external service and its account. If Healthchecks.io itself fails, nobody is told, but the alerts to Discord are not affected.
- Healthchecks.io stores what Alertmanager sends: the text of `Watchdog` and cluster-internal addresses, no secrets. Whoever has the ping URL can fake a healthy platform, so it is kept like a password.
- The check lives outside Git and has to be recreated by hand.
- Prometheus still runs on one node with a local volume. Revisit that when the data matters, not for alerting.

## Sources

- [#140](https://github.com/Karppimc/homelab-platform/issues/140) and its [plan](https://github.com/Karppimc/homelab-platform/issues/140#issuecomment-8312242761)
- [Healthchecks.io pricing](https://healthchecks.io/pricing/) and [pinging API](https://healthchecks.io/docs/http_api/), [Dead Man's Snitch plans](https://deadmanssnitch.com/plans), read 2027-01-02
- [Alertmanager 0.34 configuration](https://github.com/prometheus/alertmanager/blob/v0.34.1/docs/configuration.md)
