# One entry point for bringing the platform up and down and for the checks CI
# runs. CI (.github/workflows/validate.yml) calls the lint targets, so this file
# and the workflow cannot drift. Versions are pinned in the workflow's env block;
# this file reads them from there.
#
#   make help        every target
#   make lint        all checks, as CI runs them
#   make up          Terraform, then the playbooks (asks before applying)
#   make down        destroys the k3s VMs only (asks twice)

SHELL := bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

WORKFLOW := .github/workflows/validate.yml
TF_ROOT := infra/terraform/proxmox

# A value from the workflow's env block, e.g. $(call pin,KYVERNO_VERSION)
pin = $(shell sed -n 's/^  $(1): *"\{0,1\}\([^"]*\)"\{0,1\}$$/\1/p' $(WORKFLOW))

# Schema pins for scripts/kubeconform.sh, which every kubeconform check uses
export CRD_CATALOG_REF ?= $(call pin,CRD_CATALOG_REF)
export KUBERNETES_SCHEMA_REF ?= $(call pin,KUBERNETES_SCHEMA_REF)
export KUBERNETES_SCHEMA_VERSION ?= $(call pin,KUBERNETES_SCHEMA_VERSION)
MANIFEST_DIRS := platform/apps platform/bootstrap platform/policies platform/alerts \
	platform/cert-manager-issuers platform/pve-exporter platform/pbs-exporter platform/proxmox-hosts

# Fails with the version CI uses when a tool is missing: $(call need,kyverno,KYVERNO_VERSION)
need = command -v $(1) >/dev/null || { \
	echo "$(1) is missing; CI uses $(1) $(call pin,$(2)). See docs/new-engineer.md (install-ci-tools.sh)." >&2; \
	exit 1; }

.PHONY: help up down lint lint-terraform lint-yaml lint-ansible lint-manifests \
	check-baseline check-service-chart test-policies check-alert-rules \
	check-alertmanager check-chart-policies check-dashboards docs

help: ## List the targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  %-22s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

## ---- Platform lifecycle ----

up: ## Plan and apply Terraform (asks), then k3s, the bootstrap Secrets and Argo CD
	terraform -chdir=$(TF_ROOT) init -input=false
	terraform -chdir=$(TF_ROOT) apply
	scripts/trust-k3s-host-keys.sh
	cd ansible && ansible-playbook playbooks/k3s.yml
	cd ansible && ansible-playbook playbooks/bootstrap-secrets.yml
	cd ansible && ansible-playbook playbooks/argocd.yml

# Only the k3s VMs: the PBS VM holds every backup and has prevent_destroy, and
# the Raspberry Pi is outside this repository. Terraform asks once more itself.
down: ## Destroy the k3s VMs (never PBS or the Pi); asks before destroying
	@read -r -p "Destroy the k3s VMs (cluster and its data)? Type 'destroy k3s': " answer; \
	  [ "$$answer" = "destroy k3s" ] || { echo "Nothing destroyed."; exit 1; }
	terraform -chdir=$(TF_ROOT) destroy -target=module.k3s_node

## ---- Checks (the same as the validate workflow) ----

LINT_TARGETS := lint-terraform lint-yaml lint-ansible lint-manifests check-baseline \
	check-service-chart test-policies check-alert-rules check-alertmanager check-chart-policies \
	check-dashboards docs

lint: $(LINT_TARGETS) ## Every check CI runs, in the same order

lint-terraform: ## terraform fmt for root and modules, init without backend, validate
	@$(call need,terraform,TERRAFORM_VERSION)
	terraform -chdir=infra/terraform fmt -check -recursive -diff
	terraform -chdir=$(TF_ROOT) init -backend=false -input=false >/dev/null
	terraform -chdir=$(TF_ROOT) validate

lint-yaml: ## yamllint for the whole repository
	@$(call need,yamllint,YAMLLINT_VERSION)
	yamllint .

# The pinned collections go into ansible/.ansible/collections (git-ignored) and
# ansible-lint reads only that path. Without SCAN_SYS_PATH=false, ansible-galaxy
# counts a collection bundled in another Python environment (the pipx package
# "ansible") as installed, and ansible-lint, in its own environment, cannot find
# it. CI has no vault password: it sets ANSIBLE_VAULT_PASSWORD_FILE to a placeholder.
# The collections are cloned from GitHub at a pinned commit (requirements.yml);
# the GIT_CONFIG_* variables silence git's "detached HEAD" advice for each clone
lint-ansible: export ANSIBLE_COLLECTIONS_PATH = $(CURDIR)/ansible/.ansible/collections
lint-ansible: export ANSIBLE_COLLECTIONS_SCAN_SYS_PATH = false
lint-ansible: export GIT_CONFIG_COUNT = 1
lint-ansible: export GIT_CONFIG_KEY_0 = advice.detachedHead
lint-ansible: export GIT_CONFIG_VALUE_0 = false
lint-ansible: ## ansible-lint with the pinned collections
	@$(call need,ansible-lint,ANSIBLE_LINT_VERSION)
	cd ansible && ansible-galaxy collection install -r requirements.yml -p .ansible/collections >/dev/null
	cd ansible && ansible-lint

lint-manifests: ## kubeconform for the directories with Kubernetes manifests
	@$(call need,kubeconform,KUBECONFORM_VERSION)
	scripts/kubeconform.sh $(MANIFEST_DIRS)

check-baseline: ## Render and validate the namespace baseline for every workload file
	@$(call need,helm,HELM_VERSION)
	scripts/check-namespace-baseline.sh

check-service-chart: ## Render the service chart, schema negatives and policies
	@$(call need,helm,HELM_VERSION)
	@$(call need,kyverno,KYVERNO_VERSION)
	scripts/check-service-chart.sh

test-policies: ## kyverno test for every policy
	@$(call need,kyverno,KYVERNO_VERSION)
	kyverno test tests/policies

check-alert-rules: ## promtool check and unit tests for platform/alerts
	@$(call need,promtool,PROMETHEUS_VERSION)
	scripts/check-alert-rules.py

check-alertmanager: ## amtool check of the config, the routes and the Discord messages
	@$(call need,amtool,ALERTMANAGER_VERSION)
	scripts/check-alertmanager.py

check-chart-policies: ## Render every chart Argo CD deploys and apply the policies
	@$(call need,helm,HELM_VERSION)
	@$(call need,kyverno,KYVERNO_VERSION)
	scripts/check-chart-policies.py

check-dashboards: ## Check the Grafana dashboards and the ConfigMaps made from them
	@$(call need,promtool,PROMETHEUS_VERSION)
	@$(call need,kubectl,KUBECTL_VERSION)
	@$(call need,kubeconform,KUBECONFORM_VERSION)
	scripts/check-dashboards.py
	kubectl kustomize platform/dashboards | scripts/kubeconform.sh

docs: ## Build the documentation site with --strict
	@command -v mkdocs >/dev/null || { echo "mkdocs is missing: pip install -r docs/requirements.txt" >&2; exit 1; }
	mkdocs build --strict
