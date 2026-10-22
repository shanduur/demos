#!/usr/bin/env bash
set -euo pipefail
: "${NODE:?Set NODE.}"
: "${TALOSCONFIG:?Set TALOSCONFIG.}"
: "${TALOSCTL:?Set matching development TALOSCTL.}"
: "${ALLOW_NATIVE_PATCH:?Set ALLOW_NATIVE_PATCH=1 to stop/delete only the observed owned demo VM.}"
[[ "$ALLOW_NATIVE_PATCH" == 1 ]] || exit 1
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
ENDPOINT="${ENDPOINT:-$NODE}"
require_client
NODE_UUID="$(t get systeminformation -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" host)"
OWNER="$TALOS_ROOT/.state/native-vm/owner"
[[ -f "$OWNER" ]] || fail 'Missing native VM ownership proof; inspect any partial creation manually.'
python3 "$TALOS_ROOT/scripts/native-ownership.py" target "$OWNER" "$NODE" "$TALOSCONFIG" talos-iso-demo vm "$NODE_UUID"
VMS="$(t get virtualmachinespec -o json)"
if printf '%s\n' "$VMS" | python3 "$TALOS_ROOT/scripts/resource-absent.py" talos-iso-demo; then
    rm -f "$OWNER"
    printf 'Previously owned VM is absent; ownership proof consumed.\n'
    exit 0
fi
# Neither an unrelated same-name incarnation nor an externally edited VM matches.
t get virtualmachinespec talos-iso-demo -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" check "$OWNER" "$NODE" "$TALOSCONFIG" talos-iso-demo vm "$NODE_UUID"
demo_t patch machineconfig --patch-file "$HERE/stop-vm.yaml" --dry-run
demo_t patch machineconfig --patch-file "$HERE/stop-vm.yaml"
demo_t patch machineconfig --patch-file "$HERE/delete-vm.yaml" --dry-run
demo_t patch machineconfig --patch-file "$HERE/delete-vm.yaml"
absent() { t get virtualmachinespec -o json | python3 "$TALOS_ROOT/scripts/resource-absent.py" talos-iso-demo; }
wait_for absent
rm -f "$OWNER"
printf 'VM removed; proof consumed. Library, uploaded ISO and backing volume retained.\n'
