#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
require_release_client
load_lab
# Talos strategic merge appends list fields. Remove this named lab container
# before replay, otherwise entrypoint/args would accumulate on repeated patches.
bash "$HERE/cleanup.sh"
running() { t get containerinstancestatus -o json | python3 "$TALOS_ROOT/scripts/container-status.py" running; }
run_demo cat "$HERE/container.yaml"
demo_t patch machineconfig --patch-file "$HERE/container.yaml" --dry-run
demo_t patch machineconfig --patch-file "$HERE/container.yaml"
wait_for running
demo_t get containerlifecycle
demo_t get containerinstancestatus
demo_t containers --namespace taloscontainers
demo_t logs --namespace taloscontainers heartbeat --tail=5
printf 'Standalone container retained. Use cleanup.sh to delete its declaration.\n'
