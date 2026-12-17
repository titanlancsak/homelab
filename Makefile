.DEFAULT_GOAL := help
ANSIBLE_DIR := ansible

.PHONY: help deps secrets provision provision-check lint validate backup flux-status

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

deps: ## Install Ansible collections
	cd $(ANSIBLE_DIR) && ansible-galaxy collection install -r requirements.yml -p collections

secrets: ## Generate age key and SOPS-encrypted secrets
	./scripts/bootstrap-secrets.sh

provision: deps ## Provision the laptop (asks for sudo password)
	cd $(ANSIBLE_DIR) && ansible-playbook playbooks/site.yml --ask-become-pass

provision-check: deps ## Dry-run the playbook and show diffs
	cd $(ANSIBLE_DIR) && ansible-playbook playbooks/site.yml --ask-become-pass --check --diff

lint: ## Run yamllint, ansible-lint and shellcheck
	yamllint --strict .
	cd $(ANSIBLE_DIR) && ansible-lint --profile production
	shellcheck scripts/*.sh

validate: ## Render and schema-validate all Kubernetes manifests
	./scripts/validate-kubernetes.sh

backup: ## Run a backup and restore test now
	cd $(ANSIBLE_DIR) && ansible-playbook playbooks/backup-now.yml --ask-become-pass

flux-status: ## Show Flux reconciliation status
	flux get all -A
