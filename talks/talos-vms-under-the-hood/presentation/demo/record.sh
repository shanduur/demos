#!/usr/bin/env bash
# Records demo.cast against a disposable dev node. Re-run after every re-audit.
#   NODE, TALOSCONFIG, TALOSCTL: pinned dev build (client and node must match)
#   IMAGE: a cloud qcow2 with a serial console, uploaded to the library as guest.qcow2
set -euo pipefail
: "${NODE:?}" "${TALOSCONFIG:?}" "${TALOSCTL:?}" "${IMAGE:?}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
t() { "$TALOSCTL" --talosconfig "$TALOSCONFIG" --nodes "$NODE" --endpoints "$NODE" "$@"; }

t version  # record the pinned build; copy it onto the demo slide
t patch machineconfig --patch @"$HERE/prereqs.yaml" --dry-run
t patch machineconfig --patch @"$HERE/prereqs.yaml"
# Off-camera: wait for the library and pool before uploading / recording.
phase() { t get "$1" "$2" -o 'jsonpath={.spec.phase}' 2>/dev/null; }
until [[ "$(phase contentlibrarystatus images)" == ready ]]; do sleep 2; done
until [[ "$(phase storagepoolstatus pool1)" == ready ]]; do sleep 2; done
# Idempotent: re-runs reuse the uploaded image only if it is the same bytes.
DIGEST="sha256:$(sha256sum "$IMAGE" | cut -d' ' -f1)"
EXISTING="$(t hypervisor content-library list images | awk '$3 == "guest.qcow2" {print $2}')"
if [[ -z "$EXISTING" ]]; then
  t hypervisor content-library upload images "$IMAGE" --name guest.qcow2
elif [[ "$EXISTING" != "$DIGEST" ]]; then
  echo "guest.qcow2 on the node is $EXISTING, not $DIGEST: remove it first" >&2; exit 1
fi

# drive.py gives asciinema a pty and detaches the console at the login prompt
python3 "$HERE/drive.py" asciinema rec --overwrite --cols 110 --rows 30 --idle-time-limit 1.5 \
  -c "bash $HERE/demo.sh" "$HERE/demo.raw.cast"
node "$HERE/markers.mjs" "$HERE/demo.raw.cast" "$HERE/../public/demo.cast"

t patch machineconfig --patch @"$HERE/cleanup.yaml"
echo "wrote public/demo.cast; VM config removed (volumes kept by design, see F49)"
