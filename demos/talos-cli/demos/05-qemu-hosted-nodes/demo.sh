#!/usr/bin/env bash
set -euo pipefail
export PROVIDER=qemu
# shellcheck source=../../scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../scripts/common.sh"
require_release_client
load_lab
run_demo sudo "$TALOSCTL" cluster show --provisioner qemu --name "$CLUSTER_NAME" --state "$LAB_ROOT/clusters"
demo_t version
demo_t get disks
demo_t get volumestatus
demo_t get mountstatus
demo_k get nodes -o wide
printf 'These VMs are Talos nodes hosted by QEMU, not guests managed by a Talos hypervisor.\n'
