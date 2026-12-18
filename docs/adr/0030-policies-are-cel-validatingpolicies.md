# 0030. Policies are CEL ValidatingPolicies

- Status: Accepted
- Date: 2026-10-28

## Context

Kyverno offers two ways to write validation rules. Kyverno 1.19 deprecates ClusterPolicy in favour of ValidatingPolicy (`policies.kyverno.io/v1`), which uses CEL expressions.

## Options considered

- **ValidatingPolicy with CEL**: the supported direction, and CEL is also what Kubernetes' built-in ValidatingAdmissionPolicy uses. Chosen.
- **ClusterPolicy**: more examples around, but deprecated.

Other options were not recorded when the decision was made.

## Decision

All policies are `ValidatingPolicy` resources written in CEL; ClusterPolicy is not used.

## Consequences

- The policies follow the supported API and the language Kubernetes itself uses.
- Fewer community examples to copy; the tests carry the weight.

## Sources

- [`docs: mark phase 5 (policy as code) complete`](https://github.com/Karppimc/homelab-platform/commit/2e317bd) (2026-10-28)
