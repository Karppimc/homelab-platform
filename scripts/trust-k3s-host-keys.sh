#!/usr/bin/env bash
# Trust the SSH host keys of the k3s VMs after Terraform has created them.
#
# A re-created VM has new host keys, and Ansible checks them
# (host_key_checking = True), so the playbooks fail on the old known_hosts
# entry. For each VM this script reads its ed25519 host key from inside the VM
# through the Proxmox guest agent, compares it with the key the VM's SSH server
# presents on the LAN, and only on a match replaces the VM's known_hosts entry.
# A VM whose entry already matches is left alone, so the script is safe to re-run.
#
# Needs: terraform state in infra/terraform/proxmox, root SSH to the Proxmox
# nodes with ~/.ssh/id_ed25519_proxmox (loaded by keychain), ssh-keyscan.
set -euo pipefail

tf_root="infra/terraform/proxmox"
pve_api_host="${PVE_HOST:-192.168.1.50}"
key="${HOME}/.ssh/id_ed25519_proxmox"
timeout_s="${HOST_KEY_TIMEOUT:-600}"
# -n: ssh must not read the node list that feeds the loop below
ssh_opts=(-n -o BatchMode=yes -o ConnectTimeout=10 -i "${key}")

# Arguments are fixed words from this script, expanded on purpose before ssh
# shellcheck disable=SC2029
pve() { ssh "${ssh_opts[@]}" "root@$1" "${@:2}"; }

# name ip, one per line
nodes=$(terraform -chdir="${tf_root}" output -json k3s_nodes |
  python3 -c 'import json, sys; [print(k, v) for k, v in json.load(sys.stdin).items()]')
resources=$(pve "${pve_api_host}" pvesh get /cluster/resources --type vm --output-format json)
members=$(pve "${pve_api_host}" pvesh get /cluster/status --output-format json)

while read -r name ip; do
  # VM ID and the address of the Proxmox node that runs it
  read -r vmid node_ip < <(python3 -c '
import json, sys
name, res, mem = sys.argv[1], json.loads(sys.argv[2]), json.loads(sys.argv[3])
vm = next(v for v in res if v.get("name") == name)
node = next(m for m in mem if m.get("type") == "node" and m["name"] == vm["node"])
print(vm["vmid"], node["ip"])
' "${name}" "${resources}" "${members}")

  inside="" presented=""
  deadline=$((SECONDS + timeout_s))
  until [ -n "${inside}" ] && [ -n "${presented}" ]; do
    if [ "${SECONDS}" -ge "${deadline}" ]; then
      echo "${name}: no host key after ${timeout_s}s (guest agent or sshd not up)" >&2
      exit 1
    fi
    inside=$(pve "${node_ip}" qm guest exec "${vmid}" -- cat /etc/ssh/ssh_host_ed25519_key.pub 2>/dev/null |
      python3 -c 'import json, sys; d = json.load(sys.stdin); print(" ".join(d.get("out-data", "").split()[:2]) if d.get("exitcode") == 0 else "")' 2>/dev/null) || inside=""
    presented=$(ssh-keyscan -T 5 -t ed25519 "${ip}" 2>/dev/null | awk '{print $2, $3}' | head -1) || presented=""
    if [ -z "${inside}" ] || [ -z "${presented}" ]; then sleep 10; fi
  done

  if [ "${inside}" != "${presented}" ]; then
    echo "${name}: the key ${ip} presents does not match the key inside VM ${vmid}; not trusting it" >&2
    exit 1
  fi

  fingerprint=$(ssh-keygen -lf - <<<"${ip} ${presented}" | awk '{print $2}')
  if ssh-keygen -F "${ip}" 2>/dev/null | grep -v '^#' | awk '{print $2, $3}' | grep -qxF "${presented}"; then
    echo "${name} (${ip}): already trusted, ${fingerprint}"
    continue
  fi
  ssh-keygen -R "${ip}" >/dev/null 2>&1 || true
  echo "${ip} ${presented}" >>"${HOME}/.ssh/known_hosts"
  echo "${name} (${ip}): trusted ${fingerprint} (matches the key inside VM ${vmid})"
done <<<"${nodes}"
