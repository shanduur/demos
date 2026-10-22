#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
assert_worker
# Also usable as manual recovery after SIGKILL or a terminal/host failure.
t patch machineconfig --patch "@$HERE/recover.yaml" --mode no-reboot
wait_ready
existing="$(k get namespace "$NAMESPACE" --ignore-not-found -o name)"
if [[ -n "$existing" ]]; then
    assert_namespace
    k delete namespace "$NAMESPACE" --wait=true --timeout=120s
fi
printf 'Worker restored. Owned incident workload removed. Lab retained.\n'
