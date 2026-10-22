TALOSCTL ?= $(CURDIR)/.state/tools/talosctl
TALOS_VERSION ?= v1.14.2
PROVIDER ?= docker

.DEFAULT_GOAL := help
.PHONY: help tools offline lab qemu-lab kubernetes standalone cleanup-kubernetes cleanup-standalone teardown qemu check lint safety slides-install slides build export clean

##@ Preparation
help: ## Show available targets.
	@awk 'BEGIN {FS = ":.*##"; printf "Usage: make <target>\n"} /^[a-zA-Z0-9_-]+:.*?##/ {printf "  %-22s %s\n", $$1, $$2} /^##@/ {printf "\n%s\n", substr($$0, 5)}' $(MAKEFILE_LIST)

tools: ## Download/checksum official talosctl v1.14.2.
	TALOS_VERSION="$(TALOS_VERSION)" bash scripts/tools.sh

lab: ## Create/reuse the isolated Docker lab with private access files.
	TALOSCTL="$(TALOSCTL)" PROVIDER="$(PROVIDER)" bash scripts/setup.sh

qemu-lab: ## Create/reuse QEMU-hosted Talos nodes, requires Linux/QEMU/sudo.
	TALOSCTL="$(TALOSCTL)" PROVIDER=qemu bash scripts/setup.sh

##@ Demos
offline: ## Run the offline config validation demo.
	TALOSCTL="$(TALOSCTL)" bash demos/01-offline-config/demo.sh

kubernetes: ## Run Kubernetes workload/CRI inspection in the owned lab.
	TALOSCTL="$(TALOSCTL)" PROVIDER="$(PROVIDER)" bash demos/02-kubernetes-containers/demo.sh

standalone: ## Run standalone ContainerConfig/diagnostics in the owned lab.
	TALOSCTL="$(TALOSCTL)" PROVIDER="$(PROVIDER)" bash demos/03-standalone-container/demo.sh

cleanup-kubernetes: ## Remove only the labeled demo namespace.
	TALOSCTL="$(TALOSCTL)" PROVIDER="$(PROVIDER)" bash demos/02-kubernetes-containers/cleanup.sh

cleanup-standalone: ## Remove the owned lab's heartbeat ContainerConfig.
	TALOSCTL="$(TALOSCTL)" PROVIDER="$(PROVIDER)" bash demos/03-standalone-container/cleanup.sh

teardown: ## Destroy only the name/state matching the lab ownership marker.
	TALOSCTL="$(TALOSCTL)" PROVIDER="$(PROVIDER)" bash scripts/teardown.sh

qemu: ## Inspect QEMU-hosted Talos node VMs after qemu-lab.
	TALOSCTL="$(TALOSCTL)" bash demos/05-qemu-hosted-nodes/demo.sh

native-schema: ## Validate all preview YAML offline with an explicit development TALOSCTL.
	TALOSCTL="$(TALOSCTL)" bash demos/04-native-vm/schema-check.sh

##@ Verification
check: lint safety offline ## Check scripts/safety tests and real offline config validation.

lint: ## Shell syntax and ShellCheck warning/error findings in new scripts.
	python3 scripts/check-shell.py
	shellcheck -S warning -P SCRIPTDIR scripts/*.sh demos/*/*.sh

safety: ## Run executable negative-path tests without live infrastructure.
	python3 -m unittest discover -s tests -v

##@ Incident talk
.PHONY: incident-prepare incident incident-cleanup incident-install incident-slides incident-build incident-export
incident-prepare: ## Prepare heartbeat on the owned Docker worker, no fault injected.
	TALOSCTL="$(TALOSCTL)" PROVIDER=docker bash demos/06-no-ssh-incident/pre-demo.sh

incident: ## Break/diagnose/repair kubelet config on the owned Docker worker.
	TALOSCTL="$(TALOSCTL)" PROVIDER=docker bash demos/06-no-ssh-incident/demo.sh

incident-cleanup: ## Restore worker and remove only the labeled incident namespace.
	TALOSCTL="$(TALOSCTL)" PROVIDER=docker bash demos/06-no-ssh-incident/cleanup.sh

incident-install: ## Install locked dependencies for the short Polish talk.
	npm --prefix incident-presentation ci

incident-slides: ## Serve the short talk on 0.0.0.0:3038 (trusted networks only).
	npm --prefix incident-presentation run dev

incident-build: ## Build the short talk as a static site.
	npm --prefix incident-presentation run build

incident-export: ## Export the short talk to PDF.
	npm --prefix incident-presentation run export

##@ Presentation
slides-install: ## Install the exact locked Slidev dependencies.
	npm --prefix presentation ci

slides: ## Serve Slidev locally.
	npm --prefix presentation run dev

build: ## Build the static presentation after slides-install.
	npm --prefix presentation run build

export: ## Export the deck to PDF, requires Playwright Chromium.
	npm --prefix presentation run export

clean: ## Remove only compiled presentation output, retain state/tools/access files.
	rm -rf presentation/dist
