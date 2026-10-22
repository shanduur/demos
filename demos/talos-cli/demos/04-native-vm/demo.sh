#!/usr/bin/env bash
set -euo pipefail
# Development-only; never runs on released 1.13/1.14 clients.
: "${ALLOW_NATIVE_PATCH:?Set ALLOW_NATIVE_PATCH=1 to approve this explicitly selected disposable host.}"
[[ "$ALLOW_NATIVE_PATCH" == 1 ]] || exit 1
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
bash "$HERE/pre-demo.sh"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
ENDPOINT="${ENDPOINT:-$NODE}"
VM_ROOT="$TALOS_ROOT/.state/native-vm"
NODE_UUID="$(t get systeminformation -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" host)"
[[ "$NODE_UUID" == "$(< "$VM_ROOT/selected-host-uuid")" ]] || fail 'The selected host changed after preparation.'
run_demo cat "$HERE/library.yaml"
demo_t patch machineconfig --patch-file "$HERE/library.yaml" --dry-run
demo_t patch machineconfig --patch-file "$HERE/library.yaml"
record_library() {
    t get contentlibrarystatus talos-demo-images -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" record "$VM_ROOT/library-owner" "$NODE" "$TALOSCONFIG" talos-demo-images library "$NODE_UUID"
}
wait_for record_library
DIGEST="$(python3 - "$VM_ROOT/vm.yaml" <<'PY'
from pathlib import Path
import re
import sys
print(re.search(r"digest: '(sha256:[a-f0-9]{64})'", Path(sys.argv[1]).read_text())[1])
PY
)"
demo_t hypervisor content-library upload talos-demo-images "$ISO" --name guest.iso --digest "$DIGEST"
demo_t hypervisor content-library list talos-demo-images
run_demo cat "$VM_ROOT/vm.yaml"
demo_t patch machineconfig --patch-file "$VM_ROOT/vm.yaml" --dry-run
demo_t patch machineconfig --patch-file "$VM_ROOT/vm.yaml"
record_vm() {
    t get virtualmachinespec talos-iso-demo -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" record "$VM_ROOT/owner" "$NODE" "$TALOSCONFIG" talos-iso-demo vm "$NODE_UUID"
}
# A failed-before-create run has no VM ownership authority.
wait_for record_vm
demo_t get virtualmachinestatus -o yaml
demo_t get virtualmachinediskstatus -o yaml
demo_t get virtualmachinedomainstatus -o yaml
printf 'Wait for ready disks/running domain. Attach with console.sh; detach with Ctrl-].\n'
printf 'ISO-only boot is not a persistent installation.\n'
