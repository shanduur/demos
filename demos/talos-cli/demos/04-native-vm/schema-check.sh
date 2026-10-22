#!/usr/bin/env bash
# Offline development-schema validation only. This never boots or uploads a guest.
set -euo pipefail
: "${TALOSCTL:?Set TALOSCTL to a development client with native hypervisor support.}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=../../scripts/common.sh
source "$HERE/../../scripts/common.sh"
require_client
"$TALOSCTL" hypervisor --help >/dev/null 2>&1 || fail 'This client has no native hypervisor support.'
umask 077
SCRATCH="$TALOS_ROOT/.state/native-schema"
mkdir -p "$SCRATCH"
run_demo "$TALOSCTL" version --client
run_demo "$TALOSCTL" gen config offline-native-schema https://127.0.0.1:6443 --output-types worker --output-dir "$SCRATCH" --force
python3 - "$HERE/vm.yaml.template" "$SCRATCH/vm.yaml" <<'PY'
from pathlib import Path
import sys
# A deliberately content-free digest for syntax/reference validation. Never uploaded.
Path(sys.argv[2]).write_text(Path(sys.argv[1]).read_text().replace('@ISO_DIGEST@', 'sha256:' + '0' * 64))
PY
BASE="$SCRATCH/worker.yaml"
for document in volumes library storage-pool vm stop-vm delete-vm; do
    PATCH="$HERE/$document.yaml"
    if [[ "$document" == vm ]]; then PATCH="$SCRATCH/vm.yaml"; fi
    OUTPUT="$SCRATCH/with-$document.yaml"
    run_demo "$TALOSCTL" machineconfig patch "$BASE" --patch "@$PATCH" --output "$OUTPUT"
    run_demo "$TALOSCTL" validate --config "$OUTPUT" --mode metal
    BASE="$OUTPUT"
done
printf 'All preview documents validated offline. No node access, ISO upload, or boot was performed.\n'
