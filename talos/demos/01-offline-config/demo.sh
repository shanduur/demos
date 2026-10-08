#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
bash "$HERE/pre-demo.sh"
STATE="$TALOS_ROOT/.state/offline"
run_demo "$TALOSCTL" version --client
run_demo cat "$HERE/../03-standalone-container/container.yaml"
run_demo "$TALOSCTL" machineconfig patch "$STATE/worker.yaml" \
    --patch "@$HERE/../03-standalone-container/container.yaml" --output "$STATE/with-container.yaml"
run_demo "$TALOSCTL" validate --config "$STATE/with-container.yaml" --mode metal
run_demo "$TALOSCTL" machineconfig patch "$STATE/with-container.yaml" \
    --patch "@$HERE/../03-standalone-container/delete-container.yaml" --output "$STATE/without-container.yaml"
run_demo "$TALOSCTL" validate --config "$STATE/without-container.yaml" --mode metal
for PATCH in security-profile filesystem-trim; do
    run_demo cat "$HERE/$PATCH.yaml"
    run_demo "$TALOSCTL" machineconfig patch "$STATE/worker.yaml" \
        --patch "@$HERE/$PATCH.yaml" --output "$STATE/$PATCH.yaml"
    run_demo "$TALOSCTL" validate --config "$STATE/$PATCH.yaml" --mode metal
done
# Do not print a generated full config: it contains generated credentials.
printf 'Validated addition, deletion, isolation and trim offline. Nothing was applied.\n'
