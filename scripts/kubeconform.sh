#!/usr/bin/env bash
# Run kubeconform with the pinned schema locations. Every kubeconform check in
# the repository goes through this script, so the locations are defined once.
#
# Usage: kubeconform.sh <file or directory>...   (or a manifest on stdin)
#
# The pins come from the environment (CI and the Makefile set them), otherwise
# from the env block of .github/workflows/validate.yml. A service's CI runs
# check-service-chart.sh from a checkout of this repository without setting
# them all, and must not fall back to a moving branch:
#   KUBERNETES_SCHEMA_REF      commit of yannh/kubernetes-json-schema
#   KUBERNETES_SCHEMA_VERSION  Kubernetes version, e.g. 1.36.5
#   CRD_CATALOG_REF            commit of datreeio/CRDs-catalog
set -euo pipefail

workflow="$(dirname "$0")/../.github/workflows/validate.yml"

pin() {
  local value="${!1:-}"
  if [ -z "${value}" ]; then
    value=$(sed -n "s/^  $1: *\"\{0,1\}\([^\"]*\)\"\{0,1\}\$/\1/p" "${workflow}")
  fi
  if [ -z "${value}" ]; then
    echo "ERROR: $1 is not set and not pinned in ${workflow}" >&2
    return 1
  fi
  echo "${value}"
}

schema_ref=$(pin KUBERNETES_SCHEMA_REF)
schema_version=$(pin KUBERNETES_SCHEMA_VERSION)
catalog_ref=$(pin CRD_CATALOG_REF)

# The path is the one kubeconform builds for "default", with a commit instead of
# master. {{.StrictSuffix}} follows -strict
native="https://raw.githubusercontent.com/yannh/kubernetes-json-schema/${schema_ref}/{{.NormalizedKubernetesVersion}}-standalone{{.StrictSuffix}}/{{.ResourceKind}}{{.KindSuffix}}.json"
crds="https://raw.githubusercontent.com/datreeio/CRDs-catalog/${catalog_ref}/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json"

# The CRD catalog comes first: kubeconform asks the locations in order and takes
# the first schema it finds, so native first costs a 404 for every custom
# resource. Fewer requests leave fewer downloads that can fail in CI (#168). The
# catalog has no built-in API groups, so it cannot shadow a native schema.

# Show the command, and with it the pinned locations, in the CI log
set -x
exec kubeconform -strict -summary -kubernetes-version "${schema_version}" \
  -schema-location "${crds}" -schema-location "${native}" "$@"
