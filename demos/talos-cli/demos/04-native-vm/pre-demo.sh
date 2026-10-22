#!/usr/bin/env bash
set -euo pipefail
: "${NODE:?Set NODE to one existing development Talos node.}"
: "${TALOSCONFIG:?Set TALOSCONFIG to its explicit config path.}"
: "${TALOSCTL:?Set TALOSCTL to the matching development client.}"
: "${ISO:?Set ISO to a trusted BIOS/serial-console guest ISO.}"
[[ "$NODE" != *,* ]] || { printf 'Supply one NODE.\n' >&2; exit 1; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
ENDPOINT="${ENDPOINT:-$NODE}"
require_client
[[ -r "$ISO" ]] || fail 'ISO is not readable.'
# Fail on released clients before contacting or mutating the node.
"$TALOSCTL" hypervisor --help >/dev/null 2>&1 || fail 'This released client has no native hypervisor commands.'
"$TALOSCTL" hypervisor content-library upload --help >/dev/null
# Compare both tag and source SHA, rather than assuming --short formats both ends.
VERSION="$(t version)"
printf '%s\n' "$VERSION"
printf '%s\n' "$VERSION" | python3 -c '
import re, sys
text = sys.stdin.read()
tags = re.findall(r"Tag:\s+(\S+)", text)
shas = re.findall(r"SHA:\s+(\S+)", text)
if len(tags) != 2 or len(shas) != 2 or tags[0] != tags[1] or shas[0] != shas[1]:
    raise SystemExit("Use the same development build for client and server.")
'
t get extensions -o yaml | grep -q libvirtd || fail 'The node needs the libvirtd system extension.'
# Deliberately require a pre-provisioned filesystem volume. No disk allocation/wipe.
t get volumestatus u-vm-images
t get mountstatus u-vm-images
# Prevent list-append drift and accidental adoption of an existing named VM.
VMS="$(t get virtualmachinespec -o json)"
printf '%s\n' "$VMS" | python3 "$TALOS_ROOT/scripts/resource-absent.py" talos-iso-demo || fail 'Demo VM already exists. Stop/delete it with cleanup.sh before replay.'
umask 077
VM_ROOT="$TALOS_ROOT/.state/native-vm"
mkdir -p "$VM_ROOT"
NODE_UUID="$(t get systeminformation -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" host)"
printf '%s\n' "$NODE_UUID" > "$VM_ROOT/selected-host-uuid"
LIBRARIES="$(t get contentlibrarystatus -o json)"
if ! printf '%s' "$LIBRARIES" | python3 "$TALOS_ROOT/scripts/resource-absent.py" talos-demo-images; then
    t get contentlibrarystatus talos-demo-images -o json | python3 "$TALOS_ROOT/scripts/native-ownership.py" check "$VM_ROOT/library-owner" "$NODE" "$TALOSCONFIG" talos-demo-images library "$NODE_UUID"
fi
DIGEST="$(python3 - "$ISO" <<'PY'
import hashlib
from pathlib import Path
import sys
h = hashlib.sha256()
with Path(sys.argv[1]).open('rb') as source:
    for chunk in iter(lambda: source.read(1024 * 1024), b''):
        h.update(chunk)
print('sha256:' + h.hexdigest())
PY
)"
python3 - "$HERE/vm.yaml.template" "$TALOS_ROOT/.state/native-vm/vm.yaml" "$DIGEST" <<'PY'
from pathlib import Path
import sys
source, target, digest = sys.argv[1:]
Path(target).write_text(Path(source).read_text().replace('@ISO_DIGEST@', digest))
PY
printf 'Prepared ISO-backed VM YAML. No live configuration was changed.\n'
