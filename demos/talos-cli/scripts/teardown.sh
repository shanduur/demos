#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
require_owner
require_client
# No --force, no ambient cluster, and no automatic teardown trap.
if [[ "$PROVIDER" == qemu ]]; then
    sudo "$TALOSCTL" cluster destroy --name "$CLUSTER_NAME" --state "$LAB_ROOT/clusters"
elif [[ "$PROVIDER" == docker ]]; then
    "$TALOSCTL" cluster destroy --name "$CLUSTER_NAME" --state "$LAB_ROOT/clusters"
else
    fail 'PROVIDER must be docker or qemu.'
fi
rm -f "$LAB_ROOT/ready" "$LAB_ROOT/talosconfig" "$LAB_ROOT/kubeconfig" "$LAB_ROOT/owner"
rmdir "$LAB_ROOT/clusters" 2>/dev/null || true
rmdir "$LAB_ROOT" 2>/dev/null || true
printf 'Owned lab destroyed. Downloaded tools are retained.\n'
