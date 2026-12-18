# 0016. The k3s VMs use the CPU model x86-64-v3

- Status: Accepted
- Date: 2026-12-06

## Context

The VMs used `cpu.type = host`, which exposes each host's own CPU. The two hosts differ (Haswell and Coffee Lake), so a running VM could not move between them; moves had to be offline.

## Options considered

- **`x86-64-v3`**: the newest model both CPUs support (checked flag by flag on both hosts). VMs keep AVX2 and FMA and can live-migrate. Chosen.
- **`x86-64-v2-AES`**: safer for older hardware, but drops AVX2.
- **Keep `host`**: best performance, offline moves only.

## Decision

The k3s VMs run with `vm_cpu_type = "x86-64-v3"`.

## Consequences

- Live migration works: tested both ways with 37 ms downtime and no reboot.
- A new node must support `x86-64-v3` (Haswell or Zen 1 and newer), or every VM has to drop to `x86-64-v2-AES`.

## Sources

- [#67](https://github.com/Karppimc/homelab-platform/issues/67), [#74](https://github.com/Karppimc/homelab-platform/pull/74), [#75](https://github.com/Karppimc/homelab-platform/pull/75)
