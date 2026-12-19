#!/usr/bin/env bash
# Records make up for the README: asciinema rec docs/assets/make-up.cast -c scripts/record-make-up.sh
# Shows the date and the main commit, runs make up, then waits until every Argo CD
# Application is Synced and Healthy (at most 30 min) and lists them. Run make down first.
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="${HOME}/.kube/homelab.yaml"

show() { printf '\n\033[1;32m$ %s\033[0m\n' "$*"; "$@"; }

show date -u '+%Y-%m-%d %H:%M UTC'
show git rev-parse --short origin/main
show make up
show kubectl get nodes -o wide

printf '\nWaiting for every Argo CD application to be Synced and Healthy...\n'
deadline=$((SECONDS + 1800))
until kubectl -n argocd get applications -o json 2>/dev/null | python3 -c '
import json, sys
apps = json.load(sys.stdin)["items"]
ok = apps and all(a.get("status", {}).get("sync", {}).get("status") == "Synced"
                  and a.get("status", {}).get("health", {}).get("status") == "Healthy" for a in apps)
sys.exit(0 if ok else 1)'; do
  [ "${SECONDS}" -lt "${deadline}" ] || { echo "Not all applications healthy after 30 min"; break; }
  sleep 15
done
show kubectl -n argocd get applications
