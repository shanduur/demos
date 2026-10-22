#!/usr/bin/env bash
set -euo pipefail
: "${NODE:?Set NODE.}"
: "${TALOSCONFIG:?Set TALOSCONFIG.}"
: "${TALOSCTL:?Set matching development TALOSCTL.}"
[[ -t 0 && -t 1 ]] || { printf 'Use a real terminal for the VM console.\n' >&2; exit 1; }
"$TALOSCTL" --talosconfig "$TALOSCONFIG" --endpoints "${ENDPOINT:-$NODE}" \
    --nodes "$NODE" hypervisor console talos-iso-demo
