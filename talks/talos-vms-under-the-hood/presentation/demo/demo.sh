#!/usr/bin/env bash
# The four demo beats, typed by demo-magic. Run by record.sh inside `asciinema rec`.
# Each `mark` becomes an asciinema marker: the player pauses there until the next slide click.
# 4 marks => the demo slide sets `clicks: 4`.
set -eo pipefail  # no -u: demo-magic reads unset variables
: "${NODE:?}" "${TALOSCONFIG:?}" "${TALOSCTL:?}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TYPE_SPEED=40
. "$HERE/../../../demo-magic.sh" -n ${DEMO_MAGIC_ARGS:-}
DEMO_PROMPT="${GREEN}➜ ${CYAN}demo ${COLOR_RESET}"
cd "$HERE"

# Shown as plain `talosctl`, runs the pinned dev build against the demo node.
talosctl() { "$TALOSCTL" --talosconfig "$TALOSCONFIG" --nodes "$NODE" --endpoints "$NODE" "$@"; }

# Unknown OSC: the terminal ignores it, markers.mjs turns it into a marker.
mark() { printf '\033]1337;TalosConMarker\007'; }

# Off-camera wait (not echoed); idle time is cut by --idle-time-limit anyway.
ready() {
  sleep 2
  until [[ "$(talosctl get virtualmachinestatus demo -o 'jsonpath={.spec.stage}' 2>/dev/null)" == ready ]]; do sleep 2; done
}

clear

# Beat 1: config -> resources
pe "cat vm.yaml"
pe "talosctl patch machineconfig --patch @vm.yaml"
ready
pe "talosctl get virtualmachinespec"
pe "talosctl get virtualmachinedomainspec"
pe "talosctl get virtualmachinestatus -o yaml"
mark

# Beat 2: live serial console. Ctrl-] detaches (drive.py presses it at the login prompt).
pe "talosctl hypervisor console demo"
mark

# Beat 3: profile edit is deferred, memory edit replaces the domain
pe "talosctl patch machineconfig --patch @profile-legacy.yaml"
pe "talosctl get virtualmachinestatus"
pe "talosctl get virtualmachinedomainstatus -o yaml"
mark
# off-camera: how many boots the serial history holds before the replace
logins() { talosctl logs --kind=vm demo 2>/dev/null | grep -c "login:" || true; }
BOOTS=$(logins)
pe "talosctl patch machineconfig --patch @memory-1g.yaml"
# off-camera: wait for the replaced domain to report the new size
until [[ "$(talosctl get virtualmachinedomainstatus demo -o 'jsonpath={.spec.maxMemoryKiB}' 2>/dev/null)" == 1048576 ]]; do sleep 1; done
ready
pe "talosctl get virtualmachinedomainstatus -o yaml"
mark

# off-camera: let the replaced guest finish booting so its history ends at a login prompt
until (( $(logins) > BOOTS )); do sleep 2; done

# Beat 4: persisted serial history, independent of the live console
pe "talosctl logs --kind=vm demo --tail 20"
