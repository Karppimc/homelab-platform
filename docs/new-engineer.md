# New engineer

From an empty laptop to your first merged pull request. The platform team works this way, and so does anyone who changes the platform itself.

## 1. Workstation

All work happens in **WSL (Debian)** on Windows, not on the Windows filesystem: Ansible refuses an `ansible.cfg` from world-writable `/mnt/c` paths, and SSH rejects keys there.

1. Install WSL with Debian, then clone the repository inside it: `git clone git@github.com:Karppimc/homelab-platform.git ~/homelab-platform`.
2. Install the tools:

    | Tool | How |
    |---|---|
    | Terraform, kubectl, Helm v3.22.0 | Into `~/.local/bin`, checking each download's SHA256 |
    | Ansible | `pipx install ansible`, with `kubernetes==37.0.1` injected for `kubernetes.core.k8s` |
    | ansible-lint 26.10.1, yamllint 1.38.0 | pipx (ansible-lint with `ansible-core==2.19.14` pinned in its venv) |
    | Kyverno CLI, kubeconform, promtool, amtool, Helm | `install-ci-tools.sh` from the golden-path plugin: it reads the versions and SHA256 sums from [`validate.yml`](https://github.com/Karppimc/homelab-platform/blob/main/.github/workflows/validate.yml), so the workstation runs exactly what CI runs |
    | Python packages for the scripts | PyYAML (CI pins 6.0.3) |

3. Point kubectl at the cluster: `export KUBECONFIG=~/.kube/homelab.yaml` in `~/.bashrc`. The k3s playbook fetches that file. Without it kubectl falls back to `~/.kube/config`, which may point somewhere else.
4. Load the SSH keys through `keychain` in `~/.bashrc`, so each passphrase is asked once per session:

    ```bash
    eval "$(keychain --eval --quiet id_ed25519 id_ed25519_proxmox)"
    ```

## 2. Access

Ask the platform team for these; every secret lives in the password manager, never in Git or chat.

| What | Used for | Where it is kept |
|---|---|---|
| `~/.ssh/id_ed25519` | SSH to the k3s VMs as `santeri` | Password manager |
| `~/.ssh/id_ed25519_proxmox` | Ansible on the Proxmox hosts (root) | Password manager |
| `~/.ansible-vault-pass` | Decrypting Ansible Vault | Password manager |
| `infra/terraform/proxmox/terraform.tfvars` | Terraform's Proxmox API token | Created with `pveum`, never committed |
| `~/.kube/homelab.yaml` | kubectl | Fetched from the control plane |
| The local CA certificate | Trusting `*.home.arpa` in the browser | [Platform services, TLS](platform-services.md#tls) |
| Proxmox, PBS, Argo CD and Grafana logins | The web UIs | Password manager |

Check that everything answers: `ansible all -m ansible.builtin.ping`, `kubectl get nodes` and `terraform -chdir=infra/terraform/proxmox plan` (no changes).

## 3. Your first change

Every change follows the [golden path](golden-path.md): an issue, a branch, a pull request with a green `validate` check, a squash merge.

1. Pick an issue from the [board](https://github.com/users/Karppimc/projects/1) (Todo column), or open one from the "Course task" template.
2. `/golden-path:pick-issue <n>`: assigns it, creates `feature/<n>-<slug>` from an up-to-date `main`, moves the card to In Progress.
3. Make the change. Run the checks CI runs before you push:

    ```bash
    terraform -chdir=infra/terraform fmt -check -recursive
    yamllint .
    (cd ansible && ansible-lint)
    kyverno test tests/policies
    scripts/check-chart-policies.py
    scripts/check-alert-rules.py
    mkdocs build --strict
    ```

    The full list is in [CLAUDE.md](https://github.com/Karppimc/homelab-platform/blob/main/CLAUDE.md#common-commands).
4. Run the review skill for what you changed (`/golden-path:review-terraform`, `review-ansible`, `review-kubernetes`), then `/golden-path:create-pr`.
5. The owner reviews and squash-merges. `/golden-path:cleanup-merged-branch` deletes the branch and moves the card to Done.

Nothing reaches the cluster without a merge: Argo CD deploys `main`, and `main` only accepts pull requests with a green `validate` check ([ADR 0026](adr/0026-the-main-branch-is-protected-for-everyone.md)).
