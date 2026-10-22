#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
assert_worker
wait_ready
# get namespace must succeed so an API error is never treated as absence.
existing="$(k get namespace "$NAMESPACE" --ignore-not-found -o name)"
if [[ -n "$existing" ]]; then assert_namespace; fi
k apply -f "$HERE/workload.yaml"
k rollout status deployment/heartbeat -n "$NAMESPACE" --timeout=180s
k get pods -n "$NAMESPACE" -o wide
[[ "$(k get pod -n "$NAMESPACE" -l app=no-ssh-heartbeat -o 'jsonpath={.items[0].spec.nodeName}')" == "$WORKER_NAME" ]] || fail 'Heartbeat did not land on the worker.'
t patch machineconfig --patch "@$HERE/fault.yaml" --dry-run
t patch machineconfig --patch "@$HERE/recover.yaml" --dry-run
t patch machineconfig --patch "@$HERE/inspect-dry-run.yaml" --dry-run
printf '\nPrepared owned worker and heartbeat. No fault injected. Run demo.sh.\n'
