#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
require_release_client
load_lab
absent() { t get containerinstancestatus -o json | python3 "$TALOS_ROOT/scripts/container-status.py" absent; }
run_demo cat "$HERE/delete-container.yaml"
demo_t patch machineconfig --patch-file "$HERE/delete-container.yaml" --dry-run
demo_t patch machineconfig --patch-file "$HERE/delete-container.yaml"
wait_for absent
printf 'Standalone container instance removed.\n'
